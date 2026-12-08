# Estágio 1: Builder com ferramentas completas
FROM python:3.12-slim-bookworm AS builder

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /build

RUN python -m venv --without-pip /opt/venv
COPY requirements.txt .
RUN pip install --no-cache-dir --target=/opt/venv/lib/python3.12/site-packages -r requirements.txt

# Estágio 2: Imagem final ultra-enxuta baseada em Debian puro (zero pip/setuptools)
FROM debian:bookworm-slim

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PATH="/opt/venv/bin:$PATH" \
    PYTHONPATH="/opt/venv/lib/python3.12/site-packages"

RUN apt-get update && \
    apt-get upgrade -y && \
    apt-get install -y --no-install-recommends python3 && \
    find /usr/lib -name "*setuptools*" -o -name "*wheel*" -o -name "*pip*" | xargs rm -rf && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

RUN groupadd -r -g 10001 appgroup && \
    useradd -r -u 10001 -g appgroup -d /app -s /sbin/nologin appuser

WORKDIR /app

COPY --from=builder --chown=10001:10001 /opt/venv /opt/venv
COPY --chown=10001:10001 main.py login_ext.py k8s-devsecops-architecture.png security-scan.json /app/

USER 10001

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD python3 -c "import urllib.request; urllib.request.urlopen('http://localhost:8080', timeout=2)" || exit 1

CMD ["python3", "main.py"]







