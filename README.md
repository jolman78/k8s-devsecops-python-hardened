# Arquitetura DevSecOps Enterprise no Kubernetes (Minikube)

![Arquitetura DevSecOps](./k8s-devsecops-architecture.png)

Este projeto implementa uma pipeline completa e automatizada de **DevSecOps** para aplicações Python rodando em Kubernetes, aplicando defesa em profundidade desde a construção da imagem até o isolamento de rede, escalabilidade e criptografia de segredos.

---

## Estrutura de Arquivos (`C:\Ck8s-estudos\k8s-devsecops-python-hardened`)

| Arquivo | Função |
| :--- | :--- |
| `main.py` | Servidor HTTP em Python que lê segredos montados em memória (`/var/run/secrets/app`) e expõe a aplicação na porta `8080`. |
| `requirements.txt` | Lista de dependências Python instaladas em ambiente virtual isolado (`/opt/venv`). |
| `Dockerfile` | Build *multi-stage* com imagem final em **`debian:bookworm-slim` puro** (`152.47 MB`), sem `pip`/`setuptools`/`wheel`, com `HEALTHCHECK` nativo e usuário não-root (`UID/GID 10001`). |
| `k8s-deployment-hardened.yaml` | Define o namespace isolado (`app-segura` com `PodSecurity: restricted`), `Deployment` endurecido, `Service` e `ResourceQuota`. |
| `k8s-network-policy-zerotrust.yaml` | Implementa firewall Zero-Trust via **Calico** (`default-deny-all`), liberando apenas entrada do Ingress Controller na porta `8080` e DNS interno. |
| `k8s-hpa-autoscaling.yaml` | Configura o **Horizontal Pod Autoscaler** (1 a 5 réplicas) baseado no consumo médio de CPU (`50%`). |
| `k8s-ingress-tls.yaml` | Expõe a aplicação via **NGINX Ingress Controller** com redirecionamento forçado para HTTPS/TLS (`https://app-segura.local`). |
| `k8s-sealed-secret.yaml` | Armazena credenciais criptografadas de forma assimétrica via **Bitnami Sealed Secrets** (seguro para versionamento Git). |
| `pipeline-devsecops.ps1` | Pipeline PowerShell automatizada que audita, constrói, escaneia com **Trivy** e aplica toda a infraestrutura no cluster. |
| `iniciar-cluster.ps1` | Script de inicialização automatizada que sobe o Docker Desktop, o Minikube e o túnel HTTPS em segundo plano (MinikubeTunnelAuto). |
| `k8s-devsecops-architecture.png` | Diagrama visual isométrico da arquitetura de segurança implementada. |

---

## Camadas de Segurança Implementadas

1. **Supply Chain & Hardening de Imagem (Zero CVEs Corrigíveis):**
   * Base final em **`debian:bookworm-slim` puro** com `python3-minimal` e ambiente virtual criado com `--without-pip`.
   * Eliminação completa de `pip`, `setuptools` e `wheel` residuais, atingindo **0 vulnerabilidades corrigíveis (`Fixable = 0`) no Docker Scout e no Trivy**.
   * Execução sem privilégios administrativos (`UID 10001`, `GID 10001`, `fsGroup 10001`), sistema de arquivos raiz imutável (`readOnlyRootFilesystem: true`) e remoção total de *Linux Capabilities* (`drop: [ALL]`).
2. **Auditoria Contínua (Trivy 100/100 & Docker Scout):**
   * Validação estática de todos os manifestos e `Dockerfile` (`trivy config`) antes do build.
   * Bloqueio automático de imagens com CVEs críticas ou altas corrigíveis (`trivy image`).
   * Inspeção em tempo de execução dos recursos ativos no cluster (`trivy k8s`).
3. **Isolamento de Rede & Criptografia:**
   * Micro-segmentação com `NetworkPolicy` (Calico) bloqueando tráfego lateral e saídas externas não autorizadas.
   * Terminação TLS/HTTPS no domínio `app-segura.local` com certificado armazenado em `Secret`.
   * Descriptografia *in-cluster* de segredos via `SealedSecrets`, montados apenas em memória com permissão `0440`.
4. **Resiliência e Governança:**
   * Sondas de integridade (`readinessProbe` e `livenessProbe`).
   * Cotas rígidas de CPU, memória e quantidade de Pods (`ResourceQuota`) aliadas ao escalonamento automático (`HPA`).

---

## Pré-Requisitos do Ambiente

* **Docker Desktop** e **Minikube** iniciados com CNI Calico:
  ```powershell
  minikube start --driver=docker --base-image="kicbase/stable:v0.0.51" --kubernetes-version=v1.31.0 --cni=calico --memory=2200mb --cpus=2
  ```
* **Addons habilitados no Minikube:**
  ```powershell
  minikube addons enable metrics-server
  minikube addons enable ingress
  ```
* **Controlador Bitnami Sealed Secrets (`v0.41.2`):**
  ```powershell
  kubectl apply -f https://github.com
  ```
* **Ferramentas CLI no Windows:** `kubectl`, `trivy` (`winget install AquaSecurity.Trivy`) e `kubeseal.exe`.

---

## Como Executar o Deploy Completo

Para auditar, construir e atualizar toda a aplicação com uma nova versão de imagem:

```powershell
cd C:\Ck8s-estudos\k8s-devsecops-python-hardened
.\pipeline-devsecops.ps1 -ImageTag "1.0.1"
```

### Como Acessar via HTTPS (`https://app-segura.local`)

1. Garanta que o domínio local esteja mapeado em `C:\Windows\System32\drivers\etc\hosts`:
   ```text
   127.0.0.1 app-segura.local
   ```
2. Em uma aba do PowerShell aberta como **Administrador**, inicie o túnel de rede (mantenha aberto):
   ```powershell
   minikube tunnel
   ```
3. Acesse **`https://app-segura.local`** no navegador ou valide pelo terminal:
   ```powershell
   curl.exe -k https://app-segura.local
   ```

---

## Comandos Úteis de Auditoria e Operação

* **Verificar status dos Pods, HPA e Políticas de Rede:**
  ```powershell
  kubectl get pods,hpa,networkpolicy,ingress -n app-segura
  ```
* **Acompanhar consumo de CPU e Memória em tempo real:**
  ```powershell
  kubectl top pods -n app-segura
  ```
* **Auditar o namespace em execução com Trivy:**
  ```powershell
  trivy k8s --include-namespaces app-segura --ignore-unfixed --report summary --severity HIGH,CRITICAL
  ```

