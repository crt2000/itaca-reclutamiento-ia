"""Actualiza solamente parámetros locales, conservando DATABASE_URL y datos existentes."""
from pathlib import Path
from urllib.parse import urlsplit
import re
import secrets
from dotenv import dotenv_values

p=Path('.env')
if not p.exists():raise SystemExit('Falta .env: ejecuta desde backend y conserva tu configuración actual.')
values=dotenv_values(p)
url=urlsplit(values.get('DATABASE_URL') or '')
if url.scheme!='postgresql+psycopg' or url.hostname not in ('127.0.0.1','localhost') or url.path!='/itaca':
    raise SystemExit('DATABASE_URL no apunta a la base local itaca; no se modificó nada.')
port=url.port or 5432
if port!=5433:raise SystemExit('En este equipo se esperaba PostgreSQL local publicado en 5433; comprueba .env.')
redis_port=values.get('REDIS_PORT') or '6380'
if not redis_port.isdigit() or not 1<=int(redis_port)<=65535:raise SystemExit('REDIS_PORT no válido.')
secret=values.get('JWT_SECRET') or ''
updates={'POSTGRES_PORT':str(port),'REDIS_PORT':redis_port,'REDIS_URL':f'redis://127.0.0.1:{redis_port}/0','ALLOW_TENANT_HEADER':'false','DEMO_MODE':'true','JWT_SECRET':secret if len(secret.encode())>=32 else secrets.token_urlsafe(48)}
text=p.read_text(encoding='utf-8')
for k,v in updates.items():
    pattern=rf'(?m)^[ \t]*{k}[ \t]*=.*$'
    if re.search(pattern,text):text=re.sub(pattern,lambda _:f'{k}={v}',text)
    else:text=text.rstrip()+f'\n{k}={v}\n'
p.write_text(text,encoding='utf-8')
print(f'Configuración local preparada. PostgreSQL {port}; Redis {redis_port}. No se imprimieron secretos.')
