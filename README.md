# Arquitetura DevSecOps Corporativa no Kubernetes (Minikube & Cloud)

![Arquitetura DevSecOps](./k8s-devsecops-architecture.png)

Este projeto implementa uma arquitetura completa de **DevSecOps**, **Zero-Trust**, **Identidade Corporativa (OpenLDAP)**, **Conformidade LGPD** e **Observabilidade (Prometheus & Grafana)** para aplicações Python em Kubernetes. O ambiente abrange desde o endurecimento de imagens (*Debian Bookworm-Slim* puro com zero vulnerabilidades corrigíveis) até autenticação real de usuários em diretório LDAP, métricas em tempo real e deploy contínuo na nuvem.

---

## Estrutura de Arquivos (`C:\Ck8s-estudos\k8s-devsecops-python-hardened`)

| Arquivo | Função |
| :--- | :--- |
| `main.py` | Aplicação web Python (porta `8080` ou `PORT` dinâmica) com painel visual responsivo, relatório de auditoria em tempo real, integração `ldap3`, métricas Prometheus (`/metrics`) e endpoints REST de conformidade. |
| `login_ext.py` | Módulo de autenticação corporativa (`GET/POST /login`) que realiza *Bind DN* real contra a unidade `ou=usuarios` do **OpenLDAP** e recupera atributos do usuário (`cn` e `mail`). |
| `requirements.txt` | Dependências Python isoladas em ambiente virtual (`ldap3==2.9.1`). |
| `Dockerfile` | Build *multi-stage* baseado em **`debian:bookworm-slim` puro**, sem `pip`/`setuptools`/`wheel` residuais, com `HEALTHCHECK` e execução não-root (`UID/GID 10001`). |
| `Dockerfile.nginx-hardened` | Build *multi-stage* com **`golang:1.27.3-bookworm`** que recompila os binários Go do **NGINX Ingress Controller** (`nginx-ingress-controller`, `dbg` e `wait-shutdown`) eliminando CVEs de `stdlib`. |
| `cve_lookup.py` | Módulo de inteligência de ameaças que consulta dinamicamente a **API Google OSV.dev** (`/cve-check`) e exporta métricas de vulnerabilidades para o Prometheus/Grafana. |
| `k8s-netpol-cve-egress.yaml` | Regra de saída Zero-Trust (`Egress` TCP `443`) liberando consultas HTTPS externas apenas para APIs públicas de CVEs. |
| `k8s-deployment-hardened.yaml` | Define o namespace isolado (`app-segura`), `Deployment` endurecido, `Service` e `ResourceQuota`. |
| `k8s-openldap.yaml` | Implanta o servidor de diretório **OpenLDAP** (`osixia/openldap:1.5.0`) no cluster para registro da aplicação, autenticação de usuários e armazenamento de atributos binários (`jpegPhoto`). |
| `k8s-network-policy-zerotrust.yaml` | Firewall de microssegmentação via **Calico** (`default-deny-all`), liberando apenas entrada pelo NGINX Ingress (`8080`), DNS interno (`53`) e consulta LDAP (`389`) entre a aplicação e o diretório. |
| `k8s-observability-lite.yaml` | Implanta a stack leve de **Prometheus** (`kubernetes_sd_configs` com RBAC) e **Grafana** no namespace `observability` otimizada para baixo consumo de memória RAM. |
| `k8s-netpol-prometheus.yaml` | Regra granular de *NetworkPolicy* liberando a coleta de métricas (`scrape`) do Prometheus até o Pod da aplicação. |
| `grafana-dashboard-devsecops.json` | Painel visual pronto para importação no **Grafana** exibindo requisições HTTP, consultas autenticadas OpenLDAP, tempo de atividade e CVEs zeradas. |
| `k8s-hpa-autoscaling.yaml` | Escalonamento horizontal automático (**HPA** de 1 a 5 réplicas) baseado em consumo de CPU (`50%`). |
| `k8s-ingress-tls.yaml` | Exposição externa via **NGINX Ingress Controller** com terminação HTTPS/TLS (`https://app-segura.local`). |
| `k8s-sealed-secret.yaml` | Gestão assimétrica de credenciais em repositório Git via **Bitnami Sealed Secrets**. |
| `pipeline-devsecops.ps1` | Pipeline automatizada de auditoria estática (`trivy config`), build de imagem, varredura de CVEs (`trivy image`) e deploy no cluster. |
| `iniciar-cluster.ps1` | Script de inicialização automatizada que valida o Docker Desktop, inicia o Minikube, audita com Trivy, ativa o túnel HTTPS invisível e abre o navegador. |
| `security-scan.json` | Relatório estruturado gerado na compilação com os indicadores reais de auditoria do **Trivy** e **Docker Scout**. |

---

## Camadas de Segurança, Identidade, LGPD e Observabilidade

1. **Cadeia de Suprimentos e Imagem Ultra-Enxuta:**
   * Construção *multi-stage* partindo de **`debian:bookworm-slim` puro** com `python3` e ambiente virtual sem `pip`.
   * **Zero vulnerabilidades corrigíveis (`Fixable = 0`)** validadas tanto no **Trivy** quanto no **Docker Scout**.
   * Execução sem privilégios administrativos (`UID 10001`, `GID 10001`), `readOnlyRootFilesystem: true`, perfil `seccomp: RuntimeDefault` e remoção total de *Linux Capabilities* (`drop: [ALL]`).
2. **Diretório Corporativo OpenLDAP e Autenticação Real (`/login`):**
   * Árvore `dc=empresa,dc=local` dividida em `ou=aplicacoes` (identidade de serviço `cn=k8s-app-segura` com atributo binário `jpegPhoto`) e `ou=usuarios` (contas corporativas `inetOrgPerson`).
   * Formulário web (`/login`) validando credenciais via *Bind LDAP* direto contra o `openldap-service:389`.
3. **Rede de Confiança Zero (Calico NetworkPolicy):**
   * Política `default-deny-all` bloqueando tráfego lateral e conexões externas não autorizadas.
   * Liberação granular apenas para o **NGINX Ingress** (`8080`), **CoreDNS** (`53`), tráfego interno TCP `389` para o **OpenLDAP** e coleta de métricas pelo **Prometheus**.
4. **Governança e Adequação Técnica à LGPD (Lei nº 13.709/2018 - Art. 46):**
   * **Privacy by Design & Security by Default:** Criptografia TLS/HTTPS em trânsito, segredos montados apenas em memória RAM (`0440`) via *Sealed Secrets* e mascaramento automático de credenciais (*Data Masking*) em interfaces e logs.
   * Cabeçalhos HTTP de privacidade e proteção (`X-Content-Type-Options: nosniff`, `X-Frame-Options: DENY`, `Referrer-Policy: no-referrer`, `Cache-Control: no-store`).
5. **Observabilidade em Tempo Real (Prometheus & Grafana):**
   * Exposição nativa de métricas no formato OpenMetrics (`/metrics`) contabilizando requisições HTTP (`app_http_requests_total`), consultas e logins LDAP (`app_ldap_queries_total`), tempo contínuo de operação (`app_uptime_seconds`) e vulnerabilidades corrigíveis (`app_security_fixable_cves`).
   * Descoberta automática de Pods via `kubernetes_sd_configs` e visualização em painel dedicado no **Grafana**.

---

## Endpoints Disponíveis na Aplicação

| Rota | Método | Descrição |
| :--- | :--- | :--- |
| `/` | `GET` | Painel web responsivo em português com a ilustração isométrica carregada do OpenLDAP, status do certificado TLS, acesso rápido ao login e indicadores reais do Trivy e Docker Scout. |
| `/login` | `GET` / `POST` | Tela de autenticação corporativa que realiza *Bind DN* real contra o **OpenLDAP** e contabiliza métricas de acesso. |
| `/metrics` | `GET` | Endpoint no formato padrão **Prometheus / OpenMetrics** para coleta de telemetria e segurança. |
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
2. **Abrir o Grafana para acompanhar os gráficos em tempo real:**
   ```powershell
   kubectl port-forward svc/grafana-service -n observability 3000:80
   ```
   * Acesse `http://localhost:3000` e importe o arquivo `grafana-dashboard-devsecops.json`.
3. **Testar o login corporativo via OpenLDAP:**
   * Acesse `https://app-segura.local` no navegador.
4. **Encerrar o túnel e o cluster para liberar memória RAM:**
   ```powershell
   Stop-ScheduledTask -TaskName "MinikubeTunnelAuto"; minikube stop
   ```

---

## Deploy na Nuvem (Render)

A aplicação suporta execução nativa em plataformas de nuvem via `Dockerfile`:
* **Runtime:** `Docker` (utiliza a mesma imagem blindada `debian:bookworm-slim` com usuário não-root `UID 10001`).
* **Variáveis de Ambiente:** `API_TOKEN` (injetada de forma segura pelo painel da nuvem) e `PORT` (detectada automaticamente).
---

## Remediação de Cadeia de Suprimentos no NGINX Ingress (`Dockerfile.nginx-hardened`)

Durante as auditorias contínuas de segurança com o **Trivy**, identificamos que a imagem oficial pré-compilada do controlador comunitário (`registry.k8s.io/ingress-nginx/controller:v1.15.1`) carregava múltiplas vulnerabilidades críticas e altas na biblioteca padrão da linguagem Go (`stdlib`, `net/http`, `crypto/tls` e `crypto/x509`), como `CVE-2026-78667`, `CVE-2026-97031` e `CVE-2026-111943`, por não ter sido recompilada com versões recentes do Go após o encerramento do ciclo comunitário.

Para mitigar esse risco sem abrir mão do controlador no cluster local, implementamos uma esteira customizada de endurecimento (**`nginx-ingress-hardened:1.15.1-go1273`**):

1. **Estágio de Compilação (`golang:1.27.3-bookworm`):**
   * Clonagem do código-fonte oficial (`controller-v1.15.1`) e recompilação estática (`CGO_ENABLED=0`) com remoção de tabelas de símbolos (`-ldflags="-s -w"`) dos binários `/nginx-ingress-controller` e `/dbg`.
   * Substituição do utilitário auxiliar `/wait-shutdown` por um manipulador nativo de encerramento gracioso (`SIGTERM`/`SIGINT`) compilado sob o mesmo **Go 1.27.3**.
2. **Estágio de Execução Sem Privilégios (`USER 101`):**
   * Substituição dos três binários Go no ambiente de execução, mantendo a execução restrita com usuário não-root (`UID 101`) e validando a eliminação total das falhas de `stdlib` via **Trivy**.
3. **Inteligência Dinâmica de Vulnerabilidades (`/cve-check`):**
   * Integração nativa com a **API Google OSV.dev** (`https://osv.dev`), permitindo consultar vulnerabilidades de pacotes (`ldap3`, `openssl`, `python`, `nginx`) e CVEs específicas (`?id=CVE-...`) sob uma política de saída Zero-Trust (`k8s-netpol-cve-egress.yaml`), alimentando painéis em tempo real no **Grafana**.