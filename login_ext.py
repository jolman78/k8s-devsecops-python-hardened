import urllib.parse
from ldap3 import Server, Connection, ALL

LOGIN_HTML = """<!DOCTYPE html><html lang="pt-BR"><head><meta charset="UTF-8"><title>Login OpenLDAP</title>
<style>body{font-family:sans-serif;background:#0f172a;color:#fff;display:flex;justify-content:center;align-items:center;height:100vh;margin:0}
.box{background:#1e293b;padding:2rem;border-radius:14px;border:1px solid #334155;width:100%;max-width:360px}
input{width:100%;padding:.75rem;margin:.5rem 0 1rem;border-radius:8px;border:1px solid #475569;background:#0f172a;color:#fff;box-sizing:border-box}
button{width:100%;padding:.8rem;border:none;border-radius:8px;background:#0284c7;color:#fff;font-weight:700;cursor:pointer}
.msg{margin-top:1rem;padding:.75rem;border-radius:8px;text-align:center}.ok{background:#065f46}.err{background:#7f1d1d}</style></head>
<body><div class="box"><h2 style="text-align:center;color:#38bdf8">Login OpenLDAP</h2>
<form method="POST" action="/login"><label>Usuario (UID)</label><input type="text" name="username" placeholder="jolman" required>
<label>Senha</label><input type="password" name="password" required><button type="submit">Entrar via LDAP</button></form>{fb}
<p style="text-align:center;margin-top:1rem"><a href="/" style="color:#94a3b8;text-decoration:none">Voltar ao Painel</a></p></div></body></html>"""

def autenticar(body):
    params = urllib.parse.parse_qs(body)
    user = params.get("username", [""])[0].strip()
    pwd = params.get("password", [""])[0]
    dn = f"uid={user},ou=usuarios,dc=empresa,dc=local"
    try:
        conn = Connection(Server("openldap-service", port=389, get_info=ALL), user=dn, password=pwd, auto_bind=True)
        conn.search(dn, "(objectClass=inetOrgPerson)", attributes=["cn", "mail"])
        cn = str(conn.entries[0].cn) if conn.entries else user
        mail = str(conn.entries[0].mail) if conn.entries else ""
        conn.unbind()
        return LOGIN_HTML.replace("{fb}", f'<div class="msg ok">Autenticado!<br><strong>{cn}</strong> ({mail})</div>')
    except Exception:
        return LOGIN_HTML.replace("{fb}", '<div class="msg err">Usuario ou senha LDAP invalidos.</div>')

