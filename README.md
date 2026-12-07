# Arquitetura DevSecOps Corporativa no Kubernetes (Minikube & Cloud)

![Arquitetura DevSecOps](./k8s-devsecops-architecture.png)

Este projeto implementa uma arquitetura completa de **DevSecOps**, **Zero-Trust** e **Governança de Dados (LGPD)** para aplicações Python em Kubernetes, abrangendo desde o endurecimento de imagens (*Debian Bookworm-Slim* puro com zero vulnerabilidades corrigíveis) até autenticação em diretório **OpenLDAP**, criptografia de segredos e deploy contínuo na nuvem.

---

## Estrutura de Arquivos (`C:\Ck8s-estudos\k8s-devsecops-python-hardened`)

| Arquivo | Função |
| :--- | :--- |
| `main.py` | Aplicação web Python (porta `8080` ou `PORT` dinâmica) com painel visual animado, relatório de auditoria em tempo real, integração `ldap3` e endpoints REST de conformidade. |
| `requirements.txt` | Dependências Python isoladas em ambiente virtual (`ldap3==2.9.1`). |
| `Dockerfile` | Build *multi-stage* baseado em **`debian:bookworm-slim` puro**, sem `pip`/`setuptools`/`wheel` residuais, com `HEALTHCHECK` e execução não-root (`UID/GID 10001`). |
| `k8s-deployment-hardened.yaml` | Define o namespace isolado (`app-segura`), `Deployment` endurecido, `Service` e `ResourceQuota`. |
| `k8s-openldap.yaml` | Implanta o servidor de diretório **OpenLDAP** (`osixia/openldap:1.5.0`) no cluster para registro da aplicação e armazenamento de atributos binários (`jpegPhoto`). |
| `k8s-network-policy-zerotrust.yaml` | Firewall de microssegmentação via **Calico** (`default-deny-all`), liberando apenas entrada pelo NGINX Ingress (`8080`), DNS interno (`53`) e consulta LDAP (`389`) entre a aplicação e o diretório. |
| `k8s-hpa-autoscaling.yaml` | Escalonamento horizontal automático (**HPA** de 1 a 5 réplicas) baseado em consumo de CPU (`50%`). |
| `k8s-ingress-tls.yaml` | Exposição externa via **NGINX Ingress Controller** com terminação HTTPS/TLS (`https://app-segura.local`). |
| `k8s-sealed-secret.yaml` | Gestão assimétrica de credenciais em repositório Git via **Bitnami Sealed Secrets**. |
| `pipeline-devsecops.ps1` | Pipeline automatizada de auditoria estática (`trivy config`), build de imagem, varredura de CVEs (`trivy image`) e deploy no cluster. |
| `iniciar-cluster.ps1` | Script de inicialização automatizada que valida o Docker Desktop, inicia o Minikube, audita com Trivy, ativa o túnel HTTPS invisível e abre o navegador. |
| `security-scan.json` | Relatório estruturado gerado na compilação com os indicadores reais de auditoria do **Trivy** e **Docker Scout**. |

---

## Camadas de Segurança, Diretório e Conformidade (LGPD)

1. **Cadeia de Suprimentos e Imagem Ultra-Enxuta:**
   * Construção *multi-stage* partindo de **`debian:bookworm-slim` puro** com `python3` e ambiente virtual sem `pip`.
   * **Zero vulnerabilidades corrigíveis (`Fixable = 0`)** validadas tanto no **Trivy** quanto no **Docker Scout**.
   * Execução sem privilégios administrativos (`UID 10001`, `GID 10001`), `readOnlyRootFilesystem: true`, perfil `seccomp: RuntimeDefault` e remoção total de *Linux Capabilities* (`drop: [ALL]`).
2. **Diretório Corporativo OpenLDAP Containerizado:**
   * Árvore de diretório `dc=empresa,dc=local` com unidade organizacional dedicada (`ou=aplicacoes`).
   * Autenticação de serviço via *Bind DN* (`cn=k8s-app-segura,ou=aplicacoes,dc=empresa,dc=local`) e armazenamento/leitura dinâmica da imagem da arquitetura no atributo `jpegPhoto`.
3. **Rede de Confiança Zero (Calico NetworkPolicy):**
   * Política `default-deny-all` bloqueando tráfego lateral e conexões externas não autorizadas.
   * Liberação granular apenas para o **NGINX Ingress** na porta `8080`, resolução **CoreDNS** (`53`) e tráfego interno TCP `389` exclusivo entre `python-app-segura` e `openldap-server`.
4. **Governança e Adequação Técnica à LGPD (Lei nº 13.709/2018 - Art. 46):**
   * **Privacy by Design & Security by Default:** Criptografia TLS/HTTPS em trânsito, segredos montados apenas em memória RAM (`0440`) via *Sealed Secrets* e mascaramento automático de credenciais (*Data Masking*) em interfaces e logs.
   * Cabeçalhos HTTP de privacidade e proteção (`X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store`).

---

## Endpoints Disponíveis na Aplicação

| Rota | Método | Descrição |
| :--- | :--- | :--- |
| `/` | `GET` | Painel web responsivo em português com a ilustração isométrica animada carregada do OpenLDAP, status do certificado TLS e indicadores reais do Trivy e Docker Scout. |
| `/health` | `GET` | Sonda de integridade JSON para *Load Balancers* e *Probes* do Kubernetes. |
| `/security-audit` | `GET` | Auditoria em tempo de execução comprovando `is_root: false`, `runtime_uid: 10001`, leitura de segredo e métricas de vulnerabilidades. |
| `/lgpd-compliance` | `GET` | Relatório técnico JSON mapeando as proteções implementadas aos requisitos do **Art. 46 da LGPD**. |
| `/ldap-status` | `GET` | Testa a autenticação *Bind DN* no `openldap-service:389` e retorna os metadados do nó `cn=k8s-app-segura` em JSON. |
| `/ldap-photo` | `GET` | Extrai e serve os bytes da imagem armazenada no atributo `jpegPhoto` do OpenLDAP. |

---

## Como Executar Localmente (Kubernetes / Minikube)

1. **Subir o cluster completo e o túnel HTTPS automático:**
   ```powershell
   cd C:\Ck8s-estudos\k8s-devsecops-python-hardened
   .\iniciar-cluster.ps1
   ```
2. **Validar os endpoints localmente:**
   ```powershell
   curl.exe -sk https://app-segura.local
   curl.exe -sk https://app-segura.local
   curl.exe -sk https://app-segura.local
   curl.exe -sk https://app-segura.local
   ```
3. **Encerrar o túnel e o cluster para liberar memória RAM:**
   ```powershell
   Stop-ScheduledTask -TaskName "MinikubeTunnelAuto"; minikube stop
   ```

---

## Deploy na Nuvem (Render)

A aplicação suporta execução nativa em plataformas de nuvem via `Dockerfile`:
* **Runtime:** `Docker` (utiliza a mesma imagem blindada `debian:bookworm-slim` com usuário não-root `UID 10001`).
* **Variáveis de Ambiente:** `API_TOKEN` (injetada de forma segura pelo painel da nuvem) e `PORT` (detectada automaticamente).
