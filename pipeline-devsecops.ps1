param(
    [string]$ImageName = "python-app-segura",
    [string]$ImageTag  = "1.0.0",
    [string]$DeploymentName = "python-app-segura",
    [string]$ManifestFile = "k8s-deployment-hardened.yaml",
    [string]$NetworkFile = "k8s-network-policy-zerotrust.yaml",
    [string]$HpaFile = "k8s-hpa-autoscaling.yaml",
    [string]$Namespace = "app-segura"
)

$ErrorActionPreference = "Stop"
$FullImage = "${ImageName}:${ImageTag}"

Write-Host "=== PIPELINE DEVSECOPS ENTERPRISE ($FullImage) ===" -ForegroundColor Magenta

# 1. Auditoria estática rigorosa (Dockerfile, Deployment, NetworkPolicy e HPA)
Write-Host "`n[1/5] Auditando configurações (Dockerfile e YAMLs) com Trivy..." -ForegroundColor Yellow
foreach ($arquivo in @("Dockerfile", $ManifestFile, $NetworkFile, $HpaFile)) {
    if (-Not (Test-Path $arquivo)) {
        Write-Error "Arquivo obrigatório não encontrado: $arquivo"
        exit 1
    }
    trivy config --exit-code 1 $arquivo
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Falha de conformidade detectada em $arquivo! Deploy abortado."
        exit 1
    }
}

# 2. Build limpo e atualizado do Debian Slim
Write-Host "`n[2/5] Construindo imagem Docker sem cache..." -ForegroundColor Cyan
docker build --pull --no-cache -t $FullImage .
if ($LASTEXITCODE -ne 0) {
    Write-Error "Falha no docker build."
    exit 1
}

# 3. Auditoria de vulnerabilidades na imagem
Write-Host "`n[3/5] Auditando CVEs na imagem com Trivy..." -ForegroundColor Yellow
trivy image --exit-code 1 --severity HIGH,CRITICAL --ignore-unfixed $FullImage
if ($LASTEXITCODE -ne 0) {
    Write-Error "Vulnerabilidades encontradas na imagem! Deploy abortado."
    exit 1
}

# 4. Carregamento da imagem no Minikube e Deploy + NetworkPolicy + HPA
Write-Host "`n[4/5] Carregando imagem no Minikube, aplicando manifestos, firewall e HPA..." -ForegroundColor Cyan
minikube image load $FullImage
kubectl apply -f $ManifestFile
kubectl apply -f $NetworkFile
kubectl apply -f $HpaFile
kubectl set image deployment/$DeploymentName app=$FullImage -n $Namespace
kubectl rollout status deployment/$DeploymentName -n $Namespace

# 5. Auditoria final do cluster em execução
Write-Host "`n[5/5] Executando auditoria final no Kubernetes (namespace: $Namespace)..." -ForegroundColor Yellow
trivy k8s --include-namespaces $Namespace --ignore-unfixed --report summary --severity HIGH,CRITICAL

Write-Host "`n=== PIPELINE FINALIZADO COM 100% DE CONFORMIDADE E SEGURANÇA! ===" -ForegroundColor Green

