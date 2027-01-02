import json
import subprocess
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient
from app.core.config import settings
from app.main import create_app


@pytest.mark.parametrize('origin', ['http://localhost:51732', 'http://127.0.0.1:8080', 'http://[::1]:8001'])
def test_flutter_cors_preflight_and_401(monkeypatch, origin):
    monkeypatch.setattr(settings, 'demo_mode', True)
    monkeypatch.setattr(settings, 'cors_origins', [])
    with TestClient(create_app()) as c:
        r = c.options('/api/v1/org/puestos', headers={'Origin': origin, 'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'authorization,content-type'})
        assert r.status_code == 200
        assert r.headers['access-control-allow-origin'] == origin
        r = c.get('/api/v1/org/puestos', headers={'Origin': origin})
        assert r.status_code == 401 and r.headers['access-control-allow-origin'] == origin


@pytest.mark.parametrize('origin', ['https://evil.example', 'http://localhost.evil.example:8000', 'null'])
def test_cors_rejects_other_origins(monkeypatch, origin):
    monkeypatch.setattr(settings, 'demo_mode', True)
    monkeypatch.setattr(settings, 'cors_origins', [])
    with TestClient(create_app()) as c:
        r = c.options('/api/v1/auth/login', headers={'Origin': origin, 'Access-Control-Request-Method': 'POST'})
        assert r.status_code == 400 and 'access-control-allow-origin' not in r.headers


def test_cors_production_exact_origins(monkeypatch):
    monkeypatch.setattr(settings, 'demo_mode', False)
    monkeypatch.setattr(settings, 'cors_origins', ['https://app.example.test'])
    with TestClient(create_app()) as c:
        assert c.get('/health', headers={'Origin': 'https://app.example.test'}).headers['access-control-allow-origin'] == 'https://app.example.test'
        assert 'access-control-allow-origin' not in c.get('/health', headers={'Origin': 'http://localhost:4200'}).headers
    monkeypatch.setattr(settings, 'cors_origins', ['*'])
    with pytest.raises(ValueError):
        create_app()


def test_preparar_entorno_new_and_existing(tmp_path):
    root = Path(__file__).resolve().parents[1]
    (tmp_path / '.env.example').write_bytes((root / '.env.example').read_bytes())
    cmd = [sys.executable, str(root / 'scripts/preparar_entorno_auth.py')]
    p = subprocess.run(cmd + ['--postgres-port', '5433'], cwd=tmp_path, capture_output=True, text=True)
    assert p.returncode == 0, p.stderr
    text = (tmp_path / '.env').read_text()
    secret = next(line.split('=', 1)[1] for line in text.splitlines() if line.startswith('JWT_SECRET='))
    assert len(secret) >= 32 and secret not in p.stdout
    assert 'POSTGRES_PORT=5433' in text and '127.0.0.1:5433/itaca' in text
    assert subprocess.run(cmd, cwd=tmp_path, capture_output=True).returncode == 0
    assert (tmp_path / '.env').read_text() == text
    assert subprocess.run(cmd + ['--postgres-port', '5432'], cwd=tmp_path, capture_output=True).returncode != 0
    assert (tmp_path / '.env').read_text() == text


def test_bootstrap_matches_frontend_and_preserves_existing(SessionTest, monkeypatch, tmp_path):
    from sqlalchemy import select, func
    from app.modules.auth_tenant import bootstrap
    from app.modules.auth_tenant.models import Tenant, User
    from app.modules.auth_tenant.rbac import seed_catalog
    from app.modules.org_mof.models import Puesto
    monkeypatch.setattr(settings, 'demo_mode', True)
    monkeypatch.setattr(bootstrap, 'FILE', tmp_path / '.local_demo_credentials.json')
    # Diez correos del mock versionado en develop 32e5d9e; no depender de assets Flutter futuros.
    from uuid import UUID
    monkeypatch.setattr(settings, 'dev_tenant_id', UUID('11111111-1111-1111-1111-111111111111'))
    expected = {
        'superadmin@itaca.test': ('superadmin', True), 'equipo@rootcrew.test': ('superadmin', True),
        'admin@grupoitaca.test': ('admin_empresa', True), 'gerente@grupoitaca.test': ('gerente_unidad', True),
        'analista@grupoitaca.test': ('analista_gdh', True), 'postulante@grupoitaca.test': ('postulante', True),
        'rosa.quispe@grupoitaca.test': ('analista_gdh', False), 'admin@andinaretail.test': ('admin_empresa', True),
        'gerente@andinaretail.test': ('gerente_unidad', True), 'analista@andinaretail.test': ('analista_gdh', True),
    }
    with SessionTest() as db:
        seed_catalog(db); db.commit(); bootstrap.demo(db)
        users = {u.email: u for u in db.scalars(select(User))}
        assert set(expected) <= users.keys() and len(users) == 12
        for email, (role, active) in expected.items():
            assert users[email].rol == role and users[email].activo == active
            if email.endswith('@grupoitaca.test'): assert users[email].tenant_id == settings.dev_tenant_id
            if email.endswith('@andinaretail.test'): assert users[email].tenant_id == bootstrap.DEMO_B
            if role == 'gerente_unidad': assert users[email].unidad_id is not None
        assert db.scalar(select(func.count()).select_from(Tenant).where(Tenant.interna.is_(False))) == 2
        creds = bootstrap.FILE.read_text(encoding='utf-8')
        before = db.scalar(select(func.count()).select_from(Puesto))
        bootstrap.demo(db)
        assert bootstrap.FILE.read_text(encoding='utf-8') == creds
        assert db.scalar(select(func.count()).select_from(Puesto)) == before
