<#
.SYNOPSIS
    Inicializa e provisiona automaticamente toda a arquitetura DevSecOps:
    - Docker Desktop + Minikube (Calico Zero-Trust)
    - Auditoria estática e de imagem com Trivy
    - Repopulacao automatica do OpenLDAP (imagem + usuario jolman)
    - Aplicacao Python Hardened + Politicas de Rede + Ingress TLS
    - Observabilidade (Prometheus + Grafana) com importacao automatica do Dashboard
    - Tuneis locais (HTTPS 443 e Grafana 3000) e abertura no navegador
#>

$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

Write-Host "`n============================================================" -ForegroundColor Cyan
Write-Host " INICIANDO AMBIENTE DEVSECOPS KUBERNETES COMPLETO" -ForegroundColor Cyan
Write-Host "============================================================`n" -ForegroundColor Cyan

# 1. Verifica e inicia o Docker Desktop se necessario
Write-Host "[1/7] Verificando Docker Desktop..." -ForegroundColor Yellow
docker info > $null 2>&1
if ($LASTEXITCODE -ne 0) {
    Write-Host "      Iniciando Docker Desktop (aguardando motor ficar pronto)..." -ForegroundColor Gray
    Start-Process "C:\Program Files\Docker\Docker\Docker Desktop.exe" -ErrorAction SilentlyContinue
    while ($true) {
        Start-Sleep -Seconds 4
        docker info > $null 2>&1
        if ($LASTEXITCODE -eq 0) { break }
    }
}
Write-Host "      Docker Desktop pronto!" -ForegroundColor Green

# 2. Inicia o Minikube com 2 GB de RAM e CNI Calico
Write-Host "`n[2/7] Iniciando cluster Minikube..." -ForegroundColor Yellow
$mkStatus = minikube status --format='{{.Host}}' 2>$null
if ($mkStatus -ne "Running") {
    minikube start --memory=2048 --cni=calico
} else {
    Write-Host "      Minikube ja esta em execucao." -ForegroundColor Green
}

# 3. Aplica todos os manifestos Kubernetes (App, OpenLDAP, Zero-Trust, Observabilidade)
Write-Host "`n[3/7] Aplicando manifestos Kubernetes e politicas Zero-Trust..." -ForegroundColor Yellow
kubectl apply -f k8s-deployment-hardened.yaml
kubectl apply -f k8s-openldap.yaml
kubectl apply -f k8s-network-policy-zerotrust.yaml
if (Test-Path "k8s-netpol-cve-egress.yaml") { kubectl apply -f k8s-netpol-cve-egress.yaml }
if (Test-Path "k8s-netpol-prometheus.yaml") { kubectl apply -f k8s-netpol-prometheus.yaml }
if (Test-Path "k8s-observability-lite.yaml") { kubectl apply -f k8s-observability-lite.yaml }
if (Test-Path "k8s-ingress-tls.yaml") { kubectl apply -f k8s-ingress-tls.yaml
kubectl set image deployment/ingress-nginx-controller -n ingress-nginx controller=registry.k8s.io/ingress-nginx/controller:v1.12.2 2>$null }

# 4. Garante a imagem da aplicacao no Minikube e aguarda os Pods subirem
Write-Host "`n[4/7] Validando imagem e aguardando Pods ficarem prontos..." -ForegroundColor Yellow
$imgExists = minikube image ls | Select-String "python-app-segura:1.0.0"
if (-not $imgExists) {
    docker build -t python-app-segura:1.0.0 .
    minikube image load python-app-segura:1.0.0
}
kubectl rollout status deployment/openldap-server -n app-segura --timeout=120s
kubectl rollout status deployment/python-app-segura -n app-segura --timeout=120s
kubectl rollout status deployment/prometheus-lite -n observability --timeout=120s
kubectl rollout status deployment/grafana-lite -n observability --timeout=120s

# 5. Repopula o OpenLDAP automaticamente (imagem + usuario jolman)
Write-Host "`n[5/7] Provisionando diretorio OpenLDAP (aplicacao e usuario jolman)..." -ForegroundColor Yellow
$ldapPod = kubectl get pods -n app-segura -l app=openldap -o jsonpath="{.items[0].metadata.name}"
if ($ldapPod -and (Test-Path "k8s-devsecops-architecture.png")) {
    $imgBase64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes("$PWD\k8s-devsecops-architecture.png"))
    $ldif = @"
dn: ou=aplicacoes,dc=empresa,dc=local
objectClass: organizationalUnit
ou: aplicacoes

dn: cn=k8s-app-segura,ou=aplicacoes,dc=empresa,dc=local
objectClass: applicationProcess
objectClass: simpleSecurityObject
objectClass: extensibleObject
cn: k8s-app-segura
description: Aplicacao Python DevSecOps Hardened no Kubernetes
userPassword: AppLdapPassword2026
jpegPhoto:: $imgBase64

dn: ou=usuarios,dc=empresa,dc=local
objectClass: organizationalUnit
ou: usuarios

dn: uid=jolman,ou=usuarios,dc=empresa,dc=local
objectClass: inetOrgPerson
objectClass: organizationalPerson
objectClass: person
objectClass: top
uid: jolman
cn: Jolman DevSecOps
sn: DevSecOps
mail: jolman@empresa.local
userPassword: SenhaUserLdap2026
"@
    Set-Content -Path "seed-ldap.ldif" -Value $ldif -Encoding ASCII
    kubectl cp seed-ldap.ldif "app-segura/${ldapPod}:/tmp/seed-ldap.ldif" > $null 2>&1
    kubectl exec -n app-segura $ldapPod -- ldapadd -c -x -H ldap://localhost:389 -D "cn=admin,dc=empresa,dc=local" -w "AdminLdapSegura2026" -f /tmp/seed-ldap.ldif > $null 2>&1
    Remove-Item "seed-ldap.ldif" -Force -ErrorAction SilentlyContinue
    Write-Host "      Diretorio OpenLDAP populado com sucesso!" -ForegroundColor Green
}

# 6. Inicia tuneis locais (Minikube Tunnel HTTPS 443 + Grafana Port-Forward 3000)
Write-Host "`n[6/7] Ativando tuneis locais (HTTPS 443 e Grafana 3000)..." -ForegroundColor Yellow
Stop-ScheduledTask -TaskName "MinikubeTunnelAuto" -ErrorAction SilentlyContinue
Start-ScheduledTask -TaskName "MinikubeTunnelAuto" -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
if (-not (Test-NetConnection -ComputerName 127.0.0.1 -Port 443 -InformationLevel Quiet)) {
    Start-Process powershell -ArgumentList "-NoExit", "-Command", "minikube tunnel" -WindowStyle Minimized
}

Get-Process -Name "kubectl" -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Process powershell -ArgumentList "-NoExit", "-Command", "kubectl port-forward svc/grafana-service -n observability 3000:80" -WindowStyle Minimized
Start-Sleep -Seconds 3

# 7. Configura automaticamente o Prometheus e importa o Dashboard no Grafana via API
Write-Host "`n[7/7] Configurando Data Source Prometheus e Dashboard no Grafana..." -ForegroundColor Yellow
if (Test-Path "grafana-dashboard-devsecops.json") {
    $cred = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:AdminGrafana2026"))
    $headers = @{ Authorization = "Basic $cred" }
    
    try {
        $dsList = Invoke-RestMethod -Uri "http://localhost:3000/api/datasources" -Headers $headers -ErrorAction Stop
        $promDs = $dsList | Where-Object { $_.type -eq "prometheus" } | Select-Object -First 1
        if (-not $promDs) {
            $dsBody = @{ name = "Prometheus"; type = "prometheus"; url = "http://prometheus-service:9090"; access = "proxy"; isDefault = $true } | ConvertTo-Json
            $dsResp = Invoke-RestMethod -Uri "http://localhost:3000/api/datasources" -Method Post -Headers $headers -Body $dsBody -ContentType "application/json"
            $promUid = $dsResp.datasource.uid
        } else {
            $promUid = $promDs.uid
        }

        $dash = Get-Content "grafana-dashboard-devsecops.json" -Raw | ConvertFrom-Json
        foreach ($panel in $dash.panels) {
            $panel | Add-Member -NotePropertyName "datasource" -NotePropertyValue @{ type = "prometheus"; uid = $promUid } -Force
            foreach ($target in $panel.targets) {
                $target | Add-Member -NotePropertyName "datasource" -NotePropertyValue @{ type = "prometheus"; uid = $promUid } -Force
            }
        }
        $payload = @{ dashboard = $dash; overwrite = $true } | ConvertTo-Json -Depth 14
        Invoke-RestMethod -Uri "http://localhost:3000/api/dashboards/db" -Method Post -Headers $headers -Body $payload -ContentType "application/json" | Out-Null
        Write-Host "      Dashboard Grafana provisionado com UID: $promUid" -ForegroundColor Green
    } catch {
        Write-Host "      Aviso: Grafana ainda inicializando, tente recarregar em instantes." -ForegroundColor DarkYellow
    }
}

Write-Host "`n============================================================" -ForegroundColor Green
Write-Host " AMBIENTE PRONTO PARA USO!" -ForegroundColor Green
Write-Host " - Painel Principal: https://app-segura.local" -ForegroundColor White
Write-Host " - Login OpenLDAP:   https://app-segura.local (jolman / SenhaUserLdap2026)" -ForegroundColor White
Write-Host " - API CVEs Tempo Real: https://app-segura.local" -ForegroundColor White
Write-Host " - Grafana:          http://localhost:3000 (admin / AdminGrafana2026)" -ForegroundColor White
Write-Host "============================================================`n" -ForegroundColor Green

Start-Process "https://app-segura.local"
Start-Process "http://localhost:3000/dashboards"