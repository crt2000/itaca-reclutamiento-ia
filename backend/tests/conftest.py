import pytest
import uuid
from datetime import date, timedelta
from app.core.config import settings
from app.modules.auth_tenant.models import Tenant, User, License
from app.modules.auth_tenant.rbac import seed_catalog
from app.modules.auth_tenant.security import hash_password
from fastapi.testclient import TestClient
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.db import Base, get_db
from app.main import app
from app.modules.org_mof import models as _models  # noqa: F401

EMPRESA_A = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
EMPRESA_B = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"


@pytest.fixture()
def engine():
    from sqlalchemy import create_engine, event

    eng = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)

    @event.listens_for(eng, "connect")
    def _fk_on(dbapi_conn, _):
        dbapi_conn.execute("PRAGMA foreign_keys=ON")

    Base.metadata.create_all(eng)
    yield eng
    eng.dispose()


@pytest.fixture()
def SessionTest(engine):
    return sessionmaker(bind=engine, autoflush=False, expire_on_commit=False)


TEST_PASSWORD = "Local-Pruebas-2026!"

@pytest.fixture(scope="session")
def password_hash():
    return hash_password(TEST_PASSWORD)

@pytest.fixture()
def client(SessionTest, password_hash, monkeypatch, tmp_path):
    monkeypatch.setattr(settings,"jwt_secret","test-secret-only-not-for-production-123456789")
    monkeypatch.setattr(settings,"demo_mode",True)
    monkeypatch.setattr(settings,"smtp_host","")
    monkeypatch.chdir(tmp_path)
    today=date.today()
    with SessionTest() as db:
        seed_catalog(db)
        for tid,email,name in [(EMPRESA_A,"admin-a@example.test","Empresa A"),(EMPRESA_B,"admin-b@example.test","Empresa B")]:
            id=uuid.UUID(tid)
            db.add(Tenant(id=id,nombre=name));db.flush()
            db.add(License(tenant_id=id,plan="empresarial",max_usuarios=50,inicio=today-timedelta(days=30),fin=today+timedelta(days=30)))
            db.add(User(tenant_id=id,email=email,nombre=name,rol="admin_empresa",password_hash=password_hash))
        internal=Tenant(nombre="Plataforma",interna=True);db.add(internal);db.flush()
        db.add(User(tenant_id=internal.id,email="root@example.test",nombre="Superadmin",rol="superadmin",password_hash=password_hash))
        db.commit()

    def _get_db():
        db = SessionTest()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = _get_db
    try:
        with TestClient(app) as c:
            login=c.post("/api/v1/auth/login",json={"email":"admin-a@example.test","password":TEST_PASSWORD})
            assert login.status_code==200,login.text
            c.headers["Authorization"]="Bearer "+login.json()["access_token"]
            yield c
    finally:
        app.dependency_overrides.clear()

@pytest.fixture()
def B(client):
    login=client.post("/api/v1/auth/login",json={"email":"admin-b@example.test","password":TEST_PASSWORD})
    assert login.status_code==200,login.text
    return {"Authorization":"Bearer "+login.json()["access_token"]}


@pytest.fixture()
def estructura(client):
    """Unidad Marketing > Diseño, con Gerente y Diseñador (que le reporta)."""
    mkt = client.post("/api/v1/org/areas", json={"nombre": "Marketing", "tipo": "unidad_negocio"}).json()
    dis = client.post("/api/v1/org/areas", json={"nombre": "Diseño", "area_padre_id": mkt["id"]}).json()
    ger = client.post(
        "/api/v1/org/puestos",
        json={"nombre": "Gerente de Marketing", "codigo": "MKT-001", "area_id": mkt["id"]},
    ).json()
    disenador = client.post(
        "/api/v1/org/puestos",
        json={
            "nombre": "Diseñador Gráfico",
            "codigo": "MKT-002",
            "area_id": dis["id"],
            "reporta_a_puesto_id": ger["id"],
            "mof": {"funciones_principales": ["Diseñar flyers"], "competencias_blandas": ["Creatividad"]},
        },
    ).json()
    return {"mkt": mkt, "dis": dis, "ger": ger, "disenador": disenador}
