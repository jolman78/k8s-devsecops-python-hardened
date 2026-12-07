import os
from http.server import HTTPServer, BaseHTTPRequestHandler

def ler_segredo(nome):
    caminho = f"/var/run/secrets/app/{nome}"
    if os.path.exists(caminho):
        with open(caminho, "r", encoding="utf-8") as f:
            return f.read().strip()
    return "Nao encontrado"

class SimpleHandler(BaseHTTPRequestHandler):
    def do_GET(self):
        token = ler_segredo("API_TOKEN")
        self.send_response(200)
        self.end_headers()
        mensagem = f"App Python Debian-Slim Segura rodando no Kubernetes! (Token carregado: {token[:5]}***)"
        self.wfile.write(mensagem.encode("utf-8"))

if __name__ == "__main__":
    server = HTTPServer(("0.0.0.0", 8080), SimpleHandler)
    print("Servidor rodando na porta 8080...")
    server.serve_forever()
