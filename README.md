\# Arquitetura DevSecOps Enterprise no Kubernetes (Minikube)

![Arquitetura DevSecOps](./k8s-devsecops-architecture.png)



Este projeto implementa uma pipeline completa e automatizada de \*\*DevSecOps\*\* para aplicações Python rodando em Kubernetes, aplicando defesa em profundidade desde a construção da imagem até o isolamento de rede, escalabilidade e criptografia de segredos.



\---



\## Estrutura de Arquivos (`C:\\Ck8s-estudos`)



| Arquivo | Função |

| :--- | :--- |

| `main.py` | Servidor HTTP em Python que lê segredos montados em memória (`/var/run/secrets/app`) e expõe a aplicação na porta `8080`. |

| `requirements.txt` | Lista de dependências Python instaladas em ambiente virtual isolado (`/opt/venv`). |

| `Dockerfile` | Build \*multi-stage\* baseado em `python:3.12-slim-bookworm`, sem ferramentas de build na imagem final, com `HEALTHCHECK` nativo e usuário não-root (`UID/GID 10001`). |

| `k8s-deployment-hardened.yaml` | Define o namespace isolado (`app-segura` com `PodSecurity: restricted`), `Deployment` endurecido, `Service` e `ResourceQuota`. |

| `k8s-network-policy-zerotrust.yaml` | Implementa firewall Zero-Trust via \*\*Calico\*\* (`default-deny-all`), liberando apenas entrada do Ingress Controller na porta `8080` e DNS interno. |

| `k8s-hpa-autoscaling.yaml` | Configura o \*\*Horizontal Pod Autoscaler\*\* (1 a 5 réplicas) baseado no consumo médio de CPU (`50%`). |

| `k8s-ingress-tls.yaml` | Expõe a aplicação via \*\*NGINX Ingress Controller\*\* com redirecionamento forçado para HTTPS/TLS (`https://app-segura.local`). |

| `k8s-sealed-secret.yaml` | Armazena credenciais criptografadas de forma assimétrica via \*\*Bitnami Sealed Secrets\*\* (seguro para versionamento Git). |

| `pipeline-devsecops.ps1` | Pipeline PowerShell automatizada que audita, constrói, escaneia com \*\*Trivy\*\* e aplica toda a infraestrutura no cluster. |



\---



\## Camadas de Segurança Implementadas



1\. \*\*Supply Chain \& Hardening de Imagem:\*\*

&#x20;  \* Remoção de pacotes vulneráveis (`setuptools`, `wheel`, `pip`) na imagem final.

&#x20;  \* Execução sem privilégios administrativos (`UID 10001`, `GID 10001`, `fsGroup 10001`).

&#x20;  \* Sistema de arquivos raiz imutável (`readOnlyRootFilesystem: true`) e remoção total de \*Linux Capabilities\* (`drop: \[ALL]`).

2\. \*\*Auditoria Contínua (Trivy 100/100):\*\*

&#x20;  \* Validação estática de todos os manifestos e `Dockerfile` (`trivy config`) antes do build.

&#x20;  \* Bloqueio automático de imagens com CVEs críticas ou altas corrigíveis (`trivy image`).

&#x20;  \* Inspeção em tempo de execução dos recursos ativos no cluster (`trivy k8s`).

3\. \*\*Isolamento de Rede \& Criptografia:\*\*

&#x20;  \* Micro-segmentação com `NetworkPolicy` (Calico) bloqueando tráfego lateral e saídas externas não autorizadas.

&#x20;  \* Terminação TLS/HTTPS no domínio `app-segura.local` com certificado armazenado em `Secret`.

&#x20;  \* Descriptografia \*in-cluster\* de segredos via `SealedSecrets`, montados apenas em memória com permissão `0440`.

4\. \*\*Resiliência e Governança:\*\*

&#x20;  \* Sondas de integridade (`readinessProbe` e `livenessProbe`).

&#x20;  \* Cotas rígidas de CPU, memória e quantidade de Pods (`ResourceQuota`) aliadas ao escalonamento automático (`HPA`).



\---



\## Pré-Requisitos do Ambiente



\* \*\*Docker Desktop\*\* e \*\*Minikube\*\* iniciados com CNI Calico:

&#x20; ```powershell

&#x20; minikube start --driver=docker --base-image="kicbase/stable:v0.0.51" --kubernetes-version=v1.31.0 --cni=calico --memory=2200mb --cpus=2

&#x20; ```

\* \*\*Addons habilitados no Minikube:\*\*

&#x20; ```powershell

&#x20; minikube addons enable metrics-server

&#x20; minikube addons enable ingress

&#x20; ```

\* \*\*Controlador Bitnami Sealed Secrets (`v0.41.2`):\*\*

&#x20; ```powershell

&#x20; kubectl apply -f https://github.com

&#x20; ```

\* \*\*Ferramentas CLI no Windows:\*\* `kubectl`, `trivy` (`winget install AquaSecurity.Trivy`) e `kubeseal.exe`.



\---



\## Como Executar o Deploy Completo



Para auditar, construir e atualizar toda a aplicação com uma nova versão de imagem:



```powershell

cd C:\\Ck8s-estudos

.\\pipeline-devsecops.ps1 -ImageTag "1.0.1"

```



\### Como Acessar via HTTPS (`https://app-segura.local`)



1\. Garanta que o domínio local esteja mapeado em `C:\\Windows\\System32\\drivers\\etc\\hosts`:

&#x20;  ```text

&#x20;  127.0.0.1 app-segura.local

&#x20;  ```

2\. Em uma aba do PowerShell aberta como \*\*Administrador\*\*, inicie o túnel de rede (mantenha aberto):

&#x20;  ```powershell

&#x20;  minikube tunnel

&#x20;  ```

3\. Acesse \*\*`https://app-segura.local`\*\* no navegador ou valide pelo terminal:

&#x20;  ```powershell

&#x20;  curl.exe -k https://app-segura.local

&#x20;  ```



\---



\## Comandos Úteis de Auditoria e Operação



\* \*\*Verificar status dos Pods, HPA e Políticas de Rede:\*\*

&#x20; ```powershell

&#x20; kubectl get pods,hpa,networkpolicy,ingress -n app-segura

&#x20; ```

\* \*\*Acompanhar consumo de CPU e Memória em tempo real:\*\*

&#x20; ```powershell

&#x20; kubectl top pods -n app-segura

&#x20; ```

\* \*\*Auditar o namespace em execução com Trivy:\*\*

&#x20; ```powershell

&#x20; trivy k8s --include-namespaces app-segura --ignore-unfixed --report summary --severity HIGH,CRITICAL

&#x20; ```







