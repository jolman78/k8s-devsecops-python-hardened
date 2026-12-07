$ErrorActionPreference = "Stop"

Write-Host "=== INICIANDO CLUSTER KUBERNETES DEVSECOPS ===" -ForegroundColor Cyan

# 1. Garante que o Docker Desktop esteja ativo antes de iniciar o Minikube
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[1/5] Iniciando Docker Desktop..." -ForegroundColor Yellow
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    do {
        Start-Sleep -Seconds 5
        docker info *> $null
    } while ($LASTEXITCODE -ne 0)
}

# 2. Inicia o cluster Minikube
Write-Host "`n[2/5] Iniciando nó Minikube..." -ForegroundColor Cyan
minikube start

# 3. Aguarda o Ingress Controller e a aplicação ficarem prontos (1/1 Running)
Write-Host "`n[3/5] Aguardando Ingress Controller e Pods da aplicação..." -ForegroundColor Yellow
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=120s
kubectl rollout status deployment/python-app-segura -n app-segura --timeout=120s

# 4. Auditoria rápida de segurança da imagem e do namespace ativo com Trivy
Write-Host "`n[4/5] Validando conformidade de segurança (Trivy)..." -ForegroundColor Cyan
trivy image --ignore-unfixed --exit-code 1 --severity HIGH,CRITICAL --quiet python-app-segura:1.0.0
trivy k8s --include-namespaces app-segura --ignore-unfixed --report summary --severity HIGH,CRITICAL

# 5. Ativa o túnel invisível e aguarda a porta 443 responder antes de abrir o navegador
Write-Host "`n[5/5] Ativando túnel HTTPS em segundo plano..." -ForegroundColor Cyan
Stop-ScheduledTask -TaskName "MinikubeTunnelAuto" -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1
Start-ScheduledTask -TaskName "MinikubeTunnelAuto"

Write-Host "Aguardando porta 443 ficar ativa..." -ForegroundColor Yellow
$tentativas = 0
while (-not (Test-NetConnection -ComputerName 127.0.0.1 -Port 443 -InformationLevel Quiet -WarningAction SilentlyContinue) -and $tentativas -lt 25) {
    Start-Sleep -Seconds 2
    $tentativas++
}

Write-Host "`n=== AMBIENTE VALIDADO E PRONTO! ABRINDO https://app-segura.local ===" -ForegroundColor Green
Start-Process "https://app-segura.local"
