$ErrorActionPreference = "Stop"

Write-Host "=== INICIANDO CLUSTER KUBERNETES DEVSECOPS ===" -ForegroundColor Cyan

# 1. Garante que o Docker Desktop esteja ativo antes de iniciar o Minikube
docker info *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "[1/4] Iniciando Docker Desktop..." -ForegroundColor Yellow
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe"
    do {
        Start-Sleep -Seconds 5
        docker info *> $null
    } while ($LASTEXITCODE -ne 0)
}

# 2. Inicia o cluster Minikube
Write-Host "`n[2/4] Iniciando nó Minikube..." -ForegroundColor Cyan
minikube start

# 3. Aguarda o Ingress Controller e a aplicação ficarem prontos (1/1 Running)
Write-Host "`n[3/4] Aguardando Ingress Controller e Pods da aplicação..." -ForegroundColor Yellow
kubectl wait --namespace ingress-nginx --for=condition=ready pod --selector=app.kubernetes.io/component=controller --timeout=120s
kubectl rollout status deployment/python-app-segura -n app-segura --timeout=120s

# 4. Inicia o túnel em segundo plano (sem janelas extras) e abre o navegador
Write-Host "`n[4/4] Ativando túnel HTTPS em segundo plano..." -ForegroundColor Cyan
Start-ScheduledTask -TaskName "MinikubeTunnelAuto"
Start-Sleep -Seconds 3

Write-Host "`n=== AMBIENTE PRONTO! ABRINDO https://app-segura.local ===" -ForegroundColor Green
Start-Process "https://app-segura.local"
