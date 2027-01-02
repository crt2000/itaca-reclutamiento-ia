"""Preparar desarrollo local Docker sin cambiar una base existente ni mostrar secretos."""
import argparse
import re
import secrets
from pathlib import Path
from urllib.parse import urlsplit

from dotenv import dotenv_values


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--postgres-port', type=int, choices=(5432, 5433), help='Puerto solo para .env nuevo')
    parser.add_argument('--redis-port', type=int, help='Puerto solo para .env nuevo')
    args = parser.parse_args()
    p = Path('.env')
    if not Path('.env.example').is_file():
        raise SystemExit('Ejecuta desde backend.')
    exists = p.exists()
    values = dotenv_values(p if exists else '.env.example')
    text = (p if exists else Path('.env.example')).read_text(encoding='utf-8')
    if not exists:
        port = args.postgres_port or 5432
        redis_port = args.redis_port or 6380
        values.update(DATABASE_URL=f'postgresql+psycopg://itaca:itaca@127.0.0.1:{port}/itaca', POSTGRES_PORT=str(port), REDIS_PORT=str(redis_port), REDIS_URL=f'redis://127.0.0.1:{redis_port}/0')
    url = urlsplit(values.get('DATABASE_URL') or '')
    if url.scheme != 'postgresql+psycopg' or url.hostname not in ('127.0.0.1', 'localhost') or url.path != '/itaca' or url.username != 'itaca' or url.password != 'itaca':
        raise SystemExit('DATABASE_URL no es la conexión Docker local prevista. No se modificó nada.')
    port = url.port or 5432
    if port not in (5432, 5433) or (args.postgres_port and args.postgres_port != port):
        raise SystemExit('Puerto PostgreSQL distinto del existente. Revisa .env sin sobrescribir la base.')
    if values.get('POSTGRES_PORT') and values['POSTGRES_PORT'] != str(port):
        raise SystemExit('POSTGRES_PORT y DATABASE_URL no coinciden. Revisa .env.')
    redis_port = int(values.get('REDIS_PORT') or 6380)
    if not 1 <= redis_port <= 65535 or (args.redis_port and args.redis_port != redis_port):
        raise SystemExit('Puerto Redis no válido o distinto del existente.')
    redis_url = values.get('REDIS_URL') or f'redis://127.0.0.1:{redis_port}/0'
    r = urlsplit(redis_url)
    if r.scheme != 'redis' or r.hostname not in ('localhost', '127.0.0.1') or (r.port or 6379) != redis_port or r.path not in ('', '/0') or r.username or r.password:
        raise SystemExit('REDIS_URL no coincide con Redis local. No se modificó nada.')
    if exists and (values.get('DEMO_MODE') or '').lower() not in ('true', 'false', ''):
        raise SystemExit('DEMO_MODE no reconocido; revisar .env.')
    secret = values.get('JWT_SECRET') or ''
    updates = dict(DATABASE_URL=values['DATABASE_URL'], POSTGRES_PORT=str(port), REDIS_PORT=str(redis_port), REDIS_URL=redis_url,
                   ALLOW_TENANT_HEADER='false', DEMO_MODE='true', JWT_SECRET=secret if len(secret.encode()) >= 32 else secrets.token_urlsafe(48))
    for key, value in updates.items():
        pattern = rf'(?m)^[ \t]*{key}[ \t]*=.*$'
        if re.search(pattern, text):
            text = re.sub(pattern, lambda _: f'{key}={value}', text)
        else:
            text = text.rstrip() + f'\n{key}={value}\n'
    p.write_text(text, encoding='utf-8')
    try:
        p.chmod(0o600)
    except OSError:
        pass
    print(f'Configuración local preparada. PostgreSQL {port}; Redis {redis_port}. No se imprimieron secretos.')


if __name__ == '__main__':
    main()
