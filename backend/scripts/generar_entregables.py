"""Genera los archivos de entrega en /entregas a partir del código real.

    python scripts/generar_entregables.py

- S4_Dandy_API.json / S5_Dandy_API.json : especificación OpenAPI
- S4_Dandy_Postman.json                 : colección Postman (importar en Postman o Thunder Client)
- S5_Dandy_Plantilla.xlsx / .csv        : plantilla oficial de importación
- S5_Dandy_Prueba_con_errores.xlsx      : 34 filas, 9 con errores a propósito
- S5_Dandy_Prueba_valida.xlsx           : el mismo archivo corregido
- docs/org_mof/ejemplos.json            : request/response reales usados en CONTRATO_API.md
"""
import json
import secrets
import uuid
from datetime import date, timedelta
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "backend"))

from fastapi.testclient import TestClient  # noqa: E402
from sqlalchemy import create_engine, event  # noqa: E402
from sqlalchemy.orm import sessionmaker  # noqa: E402
from sqlalchemy.pool import StaticPool  # noqa: E402

from app.core.config import settings  # noqa: E402
from app.core.db import Base, get_db  # noqa: E402
from app.main import app  # noqa: E402
from app.modules.org_mof import import_export as ie  # noqa: E402
from app.seed import sembrar  # noqa: E402
from app.modules.auth_tenant.models import Tenant, User, License
from app.modules.auth_tenant.rbac import seed_catalog
from app.modules.auth_tenant.security import hash_password

ENTREGAS = RAIZ / "entregas"
DOCS = RAIZ / "docs" / "org_mof"
ENTREGAS.mkdir(exist_ok=True)
DOCS.mkdir(parents=True, exist_ok=True)


def _cliente():
    eng = create_engine("sqlite://", connect_args={"check_same_thread": False}, poolclass=StaticPool)

    @event.listens_for(eng, "connect")
    def _fk(c, _):
        c.execute("PRAGMA foreign_keys=ON")

    Base.metadata.create_all(eng)
    S = sessionmaker(bind=eng, autoflush=False, expire_on_commit=False)

    def _get_db():
        db = S()
        try:
            yield db
        finally:
            db.close()

    app.dependency_overrides[get_db] = _get_db
    # Solo datos y claves efímeras en memoria; nunca utiliza usuarios reales.
    settings.jwt_secret = secrets.token_urlsafe(48)
    password = secrets.token_urlsafe(24)
    with S() as db:
        seed_catalog(db)
        today = date.today()
        for tenant_id, email in ((settings.dev_tenant_id, "a@generador.test"), (uuid.UUID("22222222-2222-2222-2222-222222222222"), "b@generador.test")):
            db.add(Tenant(id=tenant_id, nombre=email)); db.flush()
            db.add(License(tenant_id=tenant_id, plan="empresarial", max_usuarios=100,
                           inicio=today-timedelta(days=1), fin=today+timedelta(days=30)))
            db.add(User(tenant_id=tenant_id, nombre=email, email=email, rol="admin_empresa", password_hash=hash_password(password)))
        db.commit()
        sembrar(db, settings.dev_tenant_id)
    c = TestClient(app)
    def login(email):
        r = c.post("/api/v1/auth/login", json={"email": email, "password": password})
        r.raise_for_status()
        return {"Authorization": "Bearer " + r.json()["access_token"]}
    return c, login("a@generador.test"), login("b@generador.test")


# ------------------------------------------------------------------ archivo de prueba (Sem. 5)
V = ""  # celda vacía
FILAS_VALIDAS = [
    # codigo, puesto, area, area_padre, tipo, reporta_a, estado, mision, funciones, resp, competencias, req_min, req_des, procesos
    ["", "", "Comercial", V, "unidad_negocio", V, V, V, V, V, V, V, V, V],
    ["COM-001", "Gerente Comercial", "Comercial", V, "unidad_negocio", V, "activo", "Dirigir la estrategia comercial", "Definir metas de venta; Aprobar descuentos", "Cumplimiento de la cuota", "Liderazgo; Negociación", "Titulado en Administración; 5 años de experiencia", "MBA", V],
    ["COM-002", "Jefe de Ventas Corporativas", "Ventas Corporativas", "Comercial", "area", "COM-001", "activo", "Gestionar cuentas corporativas", "Supervisar ejecutivos; Negociar contratos", "Cartera corporativa", "Liderazgo; Orientación a resultados", "Bachiller en Administración", "Inglés avanzado", V],
    ["COM-003", "Jefe de Ventas Retail", "Ventas Retail", "Comercial", "area", "COM-001", "activo", "Gestionar el canal retail", "Supervisar tiendas; Controlar inventario comercial", "Ventas del canal", "Liderazgo; Planificación", "Bachiller en Administración", V, V],
    ["COM-004", "Jefe de Postventa", "Postventa", "Comercial", "area", "COM-001", "activo", "Asegurar la satisfacción posterior a la venta", "Gestionar reclamos; Medir satisfacción", "Índice de satisfacción", "Empatía; Resolución de problemas", "Bachiller en carreras afines", V, V],
    ["COM-005", "Analista Comercial", "Comercial", V, V, "COM-001", "activo", "Analizar el desempeño comercial", "Elaborar reportes de venta", "Exactitud de los reportes", "Pensamiento analítico", "Excel avanzado", "Power BI", V],
]
for i in range(6, 16):  # 10 ejecutivos corporativos
    FILAS_VALIDAS.append([f"COM-{i:03d}", f"Ejecutivo Corporativo {i - 5}", "Ventas Corporativas", V, V, "COM-002", "activo", V, "Prospectar clientes; Presentar propuestas", V, "Comunicación; Persistencia", "Experiencia en ventas B2B", V, V])
for i in range(16, 26):  # 10 asesores retail
    FILAS_VALIDAS.append([f"COM-{i:03d}", f"Asesor de Tienda {i - 15}", "Ventas Retail", V, V, "COM-003", "activo", V, "Atender clientes en tienda; Registrar ventas", V, "Atención al cliente", "Secundaria completa", V, V])
for i in range(26, 31):  # 5 asesores de postventa
    FILAS_VALIDAS.append([f"COM-{i:03d}", f"Asesor de Postventa {i - 25}", "Postventa", V, V, "COM-004", "activo", V, "Atender reclamos; Hacer seguimiento", V, "Empatía; Paciencia", "6 meses en atención al cliente", V, "MAP-CON-02:participa"])
FILAS_VALIDAS += [
    ["COM-031", "Coordinador de Marketing Comercial", "Marketing Digital", V, V, "MKT-005", "activo", V, "Coordinar campañas comerciales", V, "Creatividad", "Bachiller en Marketing", V, "MAP-MKT-03:participa"],
    ["COM-032", "Practicante Comercial", "Comercial", V, V, "COM-005", "inactivo", V, "Apoyar en reportes", V, "Proactividad", "Estudiante universitario", V, V],
    ["COM-033", "Asistente de Gerencia Comercial", "Comercial", V, V, "COM-001", "activo", V, "Gestionar agenda; Preparar actas", V, "Organización", "Técnico en Secretariado", V, V],
]

# (índice de fila de datos a reemplazar, nueva fila con error, explicación)
ERRORES = [
    (7, ["COM-006", "Ejecutivo Duplicado", "Ventas Corporativas", V, V, "COM-002", "activo", V, "Vender", V, V, V, V, V], "codigo_puesto repetido (COM-006 ya está en la fila 8; esta es la fila 9)"),
    (8, ["COM-008", "", "Ventas Corporativas", V, V, "COM-002", "activo", V, "Vender", V, V, V, V, V], "puesto vacío"),
    (10, ["COM-010", "Ejecutivo Corporativo 5", "Ventas Corporativas", V, V, "COM-010", "activo", V, "Vender", V, V, V, V, V], "se reporta a sí mismo"),
    (12, ["COM-012", "Ejecutivo Corporativo 7", "Ventas Corporativas", V, V, "COM-999", "activo", V, "Vender", V, V, V, V, V], "reporta_a a un puesto que no existe"),
    (17, ["COM-017", "Asesor de Tienda 2", "Ventas Retail", V, V, "COM-003", "suspendido", V, "Atender", V, V, V, V, V], "estado inválido"),
    (19, ["COM-019", "Asesor de Tienda 4", "Tiendas Lima", "Retail Perú", "area", "COM-003", "activo", V, "Atender", V, V, V, V, V], "area_padre que no existe"),
    (21, ["COM-021", "Asesor de Tienda 6", "Ventas Retail", V, V, "COM-003", "activo", "Atender bien", V, "Puntualidad", V, V, V, V], "MOF sin funciones_principales"),
    (27, ["COM-027", "Asesor de Postventa 2", "Postventa", V, V, "COM-004", "activo", V, "Atender", V, V, V, V, "MAP-XXX-99"], "proceso MAPRO inexistente"),
    (29, ["COM-029", "Asesor de Postventa 4", "Postventa", V, "departamento_x", "COM-004", "activo", V, "Atender", V, V, V, V, V], "tipo_area inválido"),
]


def _con_errores() -> list[list[str]]:
    filas = [list(f) for f in FILAS_VALIDAS]
    for idx, fila, _ in ERRORES:
        filas[idx] = fila
    return filas


def main() -> None:
    c, T, B = _cliente()
    ejemplos: dict = {}

    def guardar(nombre, metodo, ruta, r, body=None):
        ejemplos[nombre] = {
            "metodo": metodo,
            "ruta": ruta,
            "request": body,
            "status": r.status_code,
            "response": r.json() if r.content and r.headers.get("content-type", "").startswith("application/json") else None,
        }

    A = "/api/v1/org"
    # --- áreas
    r = c.get(f"{A}/areas", params={"solo_raiz": True}, headers=T); guardar("listar_areas", "GET", f"{A}/areas?solo_raiz=true", r)
    body = {"nombre": "Recursos Humanos", "tipo": "unidad_negocio", "codigo": "RRHH"}
    r = c.post(f"{A}/areas", json=body, headers=T); guardar("crear_area", "POST", f"{A}/areas", r, body); rrhh = r.json()["id"]
    body = {"nombre": "Selección", "area_padre_id": rrhh}
    r = c.post(f"{A}/areas", json=body, headers=T); guardar("crear_subarea", "POST", f"{A}/areas", r, body); sel = r.json()["id"]
    body = {"descripcion": "Gestión del talento humano"}
    r = c.patch(f"{A}/areas/{rrhh}", json=body, headers=T); guardar("editar_area", "PATCH", f"{A}/areas/{{id}}", r, body)
    r = c.delete(f"{A}/areas/1", headers=T); guardar("error_eliminar_area_con_dependencias", "DELETE", f"{A}/areas/{{id}}", r)
    # --- procesos
    body = {"codigo": "MAP-GTH-01", "nombre": "Reclutamiento y selección", "descripcion": "Desde el requerimiento hasta la contratación"}
    r = c.post(f"{A}/procesos", json=body, headers=T); guardar("crear_proceso", "POST", f"{A}/procesos", r, body); proc = r.json()["id"]
    r = c.get(f"{A}/procesos", params={"size": 2}, headers=T); guardar("listar_procesos", "GET", f"{A}/procesos?size=2", r)
    # --- puestos
    body = {
        "nombre": "Jefe de Selección", "codigo": "GTH-001", "area_id": rrhh, "estado": "activo",
        "mof": {
            "mision": "Liderar los procesos de reclutamiento y selección.",
            "funciones_principales": ["Revisar requerimientos de personal", "Conformar la terna de candidatos"],
            "responsabilidades": ["Plazos de cobertura de plazas"],
            "competencias_blandas": ["Liderazgo", "Comunicación efectiva"],
            "requisitos_minimos": ["Titulado en Psicología", "3 años en selección de personal"],
            "requisitos_deseables": ["Diplomado en Gestión del Talento"],
        },
        "procesos": [{"proceso_id": proc, "rol": "responsable"}],
    }
    r = c.post(f"{A}/puestos", json=body, headers=T); guardar("crear_puesto", "POST", f"{A}/puestos", r, body); jefe = r.json()["id"]
    body = {"nombre": "Analista de Selección", "area_id": sel, "reporta_a_puesto_id": jefe}
    r = c.post(f"{A}/puestos", json=body, headers=T); guardar("crear_puesto_minimo", "POST", f"{A}/puestos", r, body); analista = r.json()["id"]
    r = c.get(f"{A}/puestos", params={"area_id": 1, "incluir_subareas": True, "size": 2}, headers=T)
    guardar("listar_puestos", "GET", f"{A}/puestos?area_id=1&incluir_subareas=true&size=2", r)
    r = c.get(f"{A}/puestos/{jefe}", headers=T); guardar("detalle_puesto", "GET", f"{A}/puestos/{{id}}", r)
    body = {"nombre": "Analista Senior de Selección", "estado": "activo"}
    r = c.patch(f"{A}/puestos/{analista}", json=body, headers=T); guardar("editar_puesto", "PATCH", f"{A}/puestos/{{id}}", r, body)
    body = {"funciones_principales": ["Publicar convocatorias", "Revisar CV"], "competencias_blandas": ["Organización"], "requisitos_minimos": ["Bachiller en Psicología"]}
    r = c.put(f"{A}/puestos/{analista}/mof", json=body, headers=T); guardar("guardar_mof", "PUT", f"{A}/puestos/{{id}}/mof", r, body)
    r = c.get(f"{A}/puestos/{analista}/mof", headers=T); guardar("obtener_mof", "GET", f"{A}/puestos/{{id}}/mof", r)
    body = [{"proceso_id": proc, "rol": "participa"}]
    r = c.put(f"{A}/puestos/{analista}/procesos", json=body, headers=T); guardar("vincular_procesos", "PUT", f"{A}/puestos/{{id}}/procesos", r, body)
    body = {"reporta_a_puesto_id": analista}
    r = c.patch(f"{A}/puestos/{analista}", json=body, headers=T); guardar("error_autorreporte", "PATCH", f"{A}/puestos/{{id}}", r, body)
    body = {"nombre": "", "area_id": rrhh}
    r = c.post(f"{A}/puestos", json=body, headers=T); guardar("error_validacion", "POST", f"{A}/puestos", r, body)
    body = {"nombre": "X", "codigo": "GTH-001", "area_id": rrhh}
    r = c.post(f"{A}/puestos", json=body, headers=T); guardar("error_codigo_duplicado", "POST", f"{A}/puestos", r, body)
    r = c.get(f"{A}/puestos/{jefe}", headers=B)
    guardar("error_otra_empresa", "GET", f"{A}/puestos/{{id}}  (con Bearer de otra empresa)", r)
    r = c.get(f"{A}/organigrama", headers=T)
    arbol = r.json()
    for nodo in arbol:  # recortar para el ejemplo
        nodo["subareas"] = nodo["subareas"][:1]
    ejemplos["organigrama"] = {"metodo": "GET", "ruta": f"{A}/organigrama", "request": None, "status": 200, "response": arbol[:1]}

    # --- importación
    con_errores = ie.a_xlsx(_con_errores())
    validas = ie.a_xlsx(FILAS_VALIDAS)
    r = c.post(f"{A}/importacion/vista-previa", files={"archivo": ("S5_Dandy_Prueba_con_errores.xlsx", con_errores)}, headers=T)
    lote_err = r.json()
    assert len({e["fila"] for e in lote_err["errores"]}) == len(ERRORES), lote_err["errores"]
    resumen_err = dict(lote_err); resumen_err["filas"] = lote_err["filas"][:2] + [f for f in lote_err["filas"] if not f["valido"]][:1]
    ejemplos["vista_previa_con_errores"] = {"metodo": "POST", "ruta": f"{A}/importacion/vista-previa", "request": "multipart/form-data, campo 'archivo'", "status": r.status_code, "response": resumen_err}
    r = c.post(f"{A}/importacion/{lote_err['id']}/confirmar", headers=T); guardar("error_confirmar_con_errores", "POST", f"{A}/importacion/{{lote_id}}/confirmar", r)
    ejemplos["error_confirmar_con_errores"]["response"]["error"]["detalles"] = ejemplos["error_confirmar_con_errores"]["response"]["error"]["detalles"][:3]

    r = c.post(f"{A}/importacion/vista-previa", files={"archivo": ("S5_Dandy_Prueba_valida.xlsx", validas)}, headers=T)
    lote_ok = r.json()
    assert lote_ok["errores"] == [], lote_ok["errores"]
    r = c.post(f"{A}/importacion/{lote_ok['id']}/confirmar", headers=T)
    assert r.status_code == 200, r.json()
    ok = r.json(); ok["filas"] = ok["filas"][:2]
    ejemplos["confirmar_importacion"] = {"metodo": "POST", "ruta": f"{A}/importacion/{{lote_id}}/confirmar", "request": None, "status": 200, "response": ok}
    exportado = c.get(f"{A}/exportacion", params={"formato": "xlsx"}, headers=T)
    assert exportado.status_code == 200

    # --- escribir archivos
    (ENTREGAS / "S5_Dandy_Prueba_con_errores.xlsx").write_bytes(con_errores)
    (ENTREGAS / "S5_Dandy_Prueba_valida.xlsx").write_bytes(validas)
    (ENTREGAS / "S5_Dandy_Plantilla.xlsx").write_bytes(ie.plantilla_xlsx())
    (ENTREGAS / "S5_Dandy_Plantilla.csv").write_bytes(ie.plantilla_csv())
    (ENTREGAS / "S5_Dandy_Ejemplo_exportacion.xlsx").write_bytes(exportado.content)
    spec = json.dumps(app.openapi(), ensure_ascii=False, indent=2)
    (ENTREGAS / "S4_Dandy_API.json").write_text(spec, encoding="utf-8")
    (ENTREGAS / "S5_Dandy_API.json").write_text(spec, encoding="utf-8")
    (DOCS / "ejemplos.json").write_text(json.dumps(ejemplos, ensure_ascii=False, indent=2, default=str), encoding="utf-8")
    (ENTREGAS / "S5_Dandy_Errores_esperados.md").write_text(
        "# Errores puestos a propósito en S5_Dandy_Prueba_con_errores.xlsx\n\n"
        f"El archivo tiene {len(FILAS_VALIDAS)} filas de datos; {len(ERRORES)} tienen un error.\n\n"
        "| Fila Excel | Columna | Error |\n|---|---|---|\n"
        + "\n".join(f"| {e['fila']} | {e['columna']} | {e['motivo']} |" for e in lote_err["errores"])
        + "\n\n`S5_Dandy_Prueba_valida.xlsx` es el mismo archivo corregido: se importa sin errores.\n",
        encoding="utf-8",
    )
    (ENTREGAS / "S4_Dandy_Postman.json").write_text(json.dumps(postman(ejemplos), ensure_ascii=False, indent=2), encoding="utf-8")
    print("ok:", sorted(p.name for p in ENTREGAS.iterdir()))


def postman(ejemplos: dict) -> dict:
    def req(nombre, metodo, ruta, body=None, tests=None, form=False):
        r = {
            "name": nombre,
            "request": {
                "method": metodo,
                "header": [{"key": "Authorization", "value": "Bearer {{access_token}}"}],
                "url": {"raw": "{{base_url}}" + ruta, "host": ["{{base_url}}"], "path": [p for p in ruta.split("?")[0].split("/") if p],
                        "query": [{"key": k, "value": v} for k, v in (q.split("=") for q in ruta.split("?")[1].split("&"))] if "?" in ruta else []},
            },
        }
        if body is not None:
            r["request"]["header"].append({"key": "Content-Type", "value": "application/json"})
            r["request"]["body"] = {"mode": "raw", "raw": json.dumps(body, ensure_ascii=False, indent=2)}
        if form:
            r["request"]["body"] = {"mode": "formdata", "formdata": [{"key": "archivo", "type": "file", "src": ""}]}
        if tests:
            r["event"] = [{"listen": "test", "script": {"type": "text/javascript", "exec": tests}}]
        return r

    def guarda(var, status):
        return [
            f"pm.test('status {status}', () => pm.response.to.have.status({status}));",
            f"if (pm.response.code === {status}) pm.collectionVariables.set('{var}', pm.response.json().id);" if var else "",
        ]

    A = "/api/v1/org"
    e = ejemplos
    return {
        "info": {
            "name": "HUB Ítaca · org_mof (Dandy)",
            "description": "Obtener dos access tokens mediante /api/v1/auth/login y configurar access_token y otro_access_token localmente, sin exportarlos. Ejecutar en orden con 'Run collection'. Crea un área, un puesto con su ficha MOF y lo consulta de vuelta.",
            "schema": "https://schema.getpostman.com/json/collection/v2.1.0/collection.json",
        },
        "variable": [
            {"key": "base_url", "value": "http://localhost:8000"},
            {"key": "access_token", "value": ""},
            {"key": "otro_access_token", "value": ""},
            {"key": "area_id", "value": ""}, {"key": "subarea_id", "value": ""}, {"key": "puesto_id", "value": ""},
            {"key": "subordinado_id", "value": ""}, {"key": "proceso_id", "value": ""}, {"key": "lote_id", "value": ""},
        ],
        "item": [
            {"name": "1. Áreas", "item": [
                req("Crear área (unidad de negocio)", "POST", f"{A}/areas", {"nombre": "Recursos Humanos {{$randomInt}}", "tipo": "unidad_negocio"}, guarda("area_id", 201)),
                req("Crear subárea", "POST", f"{A}/areas", {"nombre": "Selección", "area_padre_id": "{{area_id}}"}, guarda("subarea_id", 201)),
                req("Listar unidades de negocio", "GET", f"{A}/areas?solo_raiz=true", tests=guarda(None, 200)),
                req("Editar área", "PATCH", f"{A}/areas/{{{{area_id}}}}", e["editar_area"]["request"], guarda(None, 200)),
            ]},
            {"name": "2. Procesos MAPRO", "item": [
                req("Crear proceso", "POST", f"{A}/procesos", {"codigo": "MAP-{{$randomInt}}", "nombre": "Reclutamiento y selección"}, guarda("proceso_id", 201)),
                req("Listar procesos", "GET", f"{A}/procesos", tests=guarda(None, 200)),
            ]},
            {"name": "3. Puestos y ficha MOF", "item": [
                req("Crear puesto con ficha MOF", "POST", f"{A}/puestos",
                    {**e["crear_puesto"]["request"], "codigo": None, "area_id": "{{area_id}}", "procesos": [{"proceso_id": "{{proceso_id}}", "rol": "responsable"}]},
                    guarda("puesto_id", 201)),
                req("Crear puesto que le reporta", "POST", f"{A}/puestos", {"nombre": "Analista de Selección", "area_id": "{{subarea_id}}", "reporta_a_puesto_id": "{{puesto_id}}"}, guarda("subordinado_id", 201)),
                req("Consultar puesto (detalle + MOF)", "GET", f"{A}/puestos/{{{{puesto_id}}}}", tests=guarda(None, 200) + ["pm.test('tiene MOF', () => pm.expect(pm.response.json().mof.funciones_principales.length).to.be.above(0));"]),
                req("Listar puestos de la unidad (con subáreas)", "GET", f"{A}/puestos?area_id={{{{area_id}}}}&incluir_subareas=true", tests=guarda(None, 200) + ["pm.test('2 puestos', () => pm.expect(pm.response.json().total).to.eql(2));"]),
                req("Buscar puestos por texto", "GET", f"{A}/puestos?q=selecci", tests=guarda(None, 200)),
                req("Guardar ficha MOF del subordinado", "PUT", f"{A}/puestos/{{{{subordinado_id}}}}/mof", e["guardar_mof"]["request"], guarda(None, 200)),
                req("Obtener ficha MOF", "GET", f"{A}/puestos/{{{{subordinado_id}}}}/mof", tests=guarda(None, 200)),
                req("Editar puesto", "PATCH", f"{A}/puestos/{{{{subordinado_id}}}}", e["editar_puesto"]["request"], guarda(None, 200)),
                req("Organigrama (árbol)", "GET", f"{A}/organigrama", tests=guarda(None, 200)),
            ]},
            {"name": "4. Validaciones (deben fallar)", "item": [
                req("Puesto que se reporta a sí mismo → 422", "PATCH", f"{A}/puestos/{{{{puesto_id}}}}", {"reporta_a_puesto_id": "{{puesto_id}}"}, guarda(None, 422)),
                req("Ciclo en la línea de mando → 422", "PATCH", f"{A}/puestos/{{{{puesto_id}}}}", {"reporta_a_puesto_id": "{{subordinado_id}}"}, guarda(None, 422)),
                req("Nombre vacío → 422", "POST", f"{A}/puestos", {"nombre": "", "area_id": "{{area_id}}"}, guarda(None, 422)),
                req("Eliminar puesto con subordinados → 409", "DELETE", f"{A}/puestos/{{{{puesto_id}}}}", tests=guarda(None, 409)),
                {**req("Otra empresa no ve el puesto → 404", "GET", f"{A}/puestos/{{{{puesto_id}}}}", tests=guarda(None, 404)),
                 "request": {**req("x", "GET", f"{A}/puestos/{{{{puesto_id}}}}")["request"], "header": [{"key": "Authorization", "value": "Bearer {{otro_access_token}}"}]}},
            ]},
            {"name": "5. Importación y exportación", "item": [
                req("Descargar plantilla", "GET", f"{A}/importacion/plantilla?formato=xlsx", tests=guarda(None, 200)),
                req("Vista previa (elegir archivo en Body > archivo)", "POST", f"{A}/importacion/vista-previa", form=True, tests=guarda("lote_id", 201)),
                req("Consultar lote", "GET", f"{A}/importacion/{{{{lote_id}}}}", tests=guarda(None, 200)),
                req("Confirmar carga (todo o nada)", "POST", f"{A}/importacion/{{{{lote_id}}}}/confirmar"),
                req("Exportar organigrama Excel", "GET", f"{A}/exportacion?formato=xlsx", tests=guarda(None, 200)),
                req("Exportar organigrama CSV", "GET", f"{A}/exportacion?formato=csv", tests=guarda(None, 200)),
            ]},
        ],
    }


if __name__ == "__main__":
    main()
