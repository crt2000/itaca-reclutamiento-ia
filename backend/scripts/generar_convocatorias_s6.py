"""S6-N2: genera los entregables de convocatorias con la API real, sobre una base SQLite en memoria.

    python scripts/generar_convocatorias_s6.py

- entregas/S6_Dandy_Convocatorias_ejemplo.json : 2 convocatorias generadas por HTTP desde solicitudes aprobadas
  (Diseñador Gráfico de Marketing y Asesor de Atención de Conversemos).
- entregas/S6_Dandy_API.json                   : especificación OpenAPI con /convocatorias.

Los MOF usados son los DATOS DE EJEMPLO de app/seed.py hasta recibir los MOF reales de Ítaca.
No se conecta a la base local ni usa usuarios reales; contraseñas y claves son efímeras.
"""
import json
import secrets
import sys
from datetime import date, timedelta
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / 'backend'))

from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import create_engine, event, select  # noqa: E402
from sqlalchemy.orm import sessionmaker  # noqa: E402
from sqlalchemy.pool import StaticPool  # noqa: E402

from app.core.config import settings  # noqa: E402
from app.core.db import Base, get_db  # noqa: E402
from app.main import app  # noqa: E402
from app.modules.auth_tenant.models import License, Tenant, User  # noqa: E402
from app.modules.auth_tenant.rbac import seed_catalog  # noqa: E402
from app.modules.auth_tenant.security import hash_password  # noqa: E402
from app.modules.org_mof.models import Area, Puesto  # noqa: E402
from app.modules.recruitment.service import hoy  # noqa: E402
from app.seed import sembrar  # noqa: E402

API = '/api/v1'
ENTREGAS = RAIZ / 'entregas'
CASOS = [  # (unidad, código de puesto, motivo interno, cantidad)
    ('Marketing', 'MKT-003', 'Incremento de campañas del primer trimestre.', 2),
    ('Conversemos', 'CON-003', 'Reemplazo por renuncia de un asesor del turno tarde.', 1),
]


def generar():
    """Crea las convocatorias en una base en memoria. Devuelve (cliente HTTP, call, cabecera GDH, ejemplos)."""
    eng = create_engine('sqlite://', connect_args={'check_same_thread': False}, poolclass=StaticPool)

    @event.listens_for(eng, 'connect')
    def _fk(c, _):
        c.execute('PRAGMA foreign_keys=ON')

    Base.metadata.create_all(eng)
    S = sessionmaker(bind=eng, autoflush=False, expire_on_commit=False)

    def _get_db():
        db = S()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = _get_db
    settings.jwt_secret = secrets.token_urlsafe(48)
    password = secrets.token_urlsafe(24)
    tid = settings.dev_tenant_id
    with S() as db:
        seed_catalog(db)
        db.add(Tenant(id=tid, nombre='Grupo Ítaca (demo)')); db.flush()
        db.add(License(tenant_id=tid, plan='empresarial', max_usuarios=100, inicio=date.today() - timedelta(days=1), fin=date.today() + timedelta(days=30)))
        db.commit()
        sembrar(db, tid)
        unidades = {a.nombre: a.id for a in db.scalars(select(Area).where(Area.tenant_id == tid, Area.area_padre_id.is_(None)))}
        puestos = {p.codigo: p.id for p in db.scalars(select(Puesto).where(Puesto.tenant_id == tid))}
        db.add(User(tenant_id=tid, nombre='Analista GDH (demo)', email='gdh@generador.test', rol='analista_gdh', password_hash=hash_password(password)))
        for unidad, *_ in CASOS:
            db.add(User(tenant_id=tid, nombre=f'Gerente {unidad} (demo)', email=f'gerente-{unidad.lower()}@generador.test',
                        rol='gerente_unidad', unidad_id=unidades[unidad], password_hash=hash_password(password)))
        db.commit()

    c = TestClient(app)

    def call(method, path, headers, expected=200, **kwargs):
        r = c.request(method, API + path, headers=headers, **kwargs)
        if r.status_code != expected:
            raise SystemExit(f'{method} {path}: esperado {expected}, recibido {r.status_code}: {r.text}')
        return r.json()

    def login(email):
        return {'Authorization': 'Bearer ' + call('POST', '/auth/login', None, json={'email': email, 'password': password})['access_token']}

    gdh = login('gdh@generador.test')
    ejemplos = []
    for unidad, codigo, motivo, cantidad in CASOS:
        ger = login(f'gerente-{unidad.lower()}@generador.test')
        estado = call('GET', '/org/organigrama/estado', ger, params={'unidad_id': unidades[unidad]})
        call('POST', '/org/organigrama/validar', ger, json={'unidad_id': unidades[unidad], 'revision': estado['revision']})
        solicitud = {'puesto_id': puestos[codigo], 'motivo': motivo, 'cantidad': cantidad,
                     'fecha_requerida': str(hoy() + timedelta(days=30)), 'perfil_version': 1}
        req = call('POST', '/requerimientos', ger, 201, json=solicitud)
        call('POST', f"/requerimientos/{req['id']}/enviar", ger)
        call('POST', f"/requerimientos/{req['id']}/aprobar", gdh)
        conv = call('POST', '/convocatorias', gdh, 201, json={'requerimiento_id': req['id']})
        ejemplos.append({'puesto': codigo, 'solicitud_aprobada': {k: req[k] for k in ('id', 'puesto_nombre', 'area_nombre', 'cantidad', 'fecha_requerida', 'perfil_version')},
                         'request': {'method': 'POST', 'url': API + '/convocatorias', 'body': {'requerimiento_id': req['id']}},
                         'response_201': conv})
    return c, call, gdh, ejemplos


def main():
    *_, ejemplos = generar()
    ENTREGAS.mkdir(exist_ok=True)
    (ENTREGAS / 'S6_Dandy_Convocatorias_ejemplo.json').write_text(json.dumps({
        'nota': 'Generado con scripts/generar_convocatorias_s6.py. MOF de ejemplo (app/seed.py) hasta recibir los MOF reales.',
        'convocatorias': ejemplos}, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    (ENTREGAS / 'S6_Dandy_API.json').write_text(json.dumps(app.openapi(), ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    for e in ejemplos:
        print(f"{e['puesto']}: {e['response_201']['titulo']} ({e['response_201']['estado']})")
    print('Entregables en', ENTREGAS)


if __name__ == '__main__':
    main()
