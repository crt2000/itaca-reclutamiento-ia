import pytest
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


@pytest.fixture()
def client(SessionTest):
    def _get_db():
        db = SessionTest()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = _get_db
    with TestClient(app, headers={"X-Tenant-ID": EMPRESA_A}) as c:
        yield c
    app.dependency_overrides.clear()


@pytest.fixture()
def B():
    """Headers para actuar como la empresa B."""
    return {"X-Tenant-ID": EMPRESA_B}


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
