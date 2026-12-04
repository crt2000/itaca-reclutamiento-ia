import csv
import io

from openpyxl import load_workbook

from app.modules.org_mof.import_export import NOMBRES_COLUMNAS, a_xlsx

API = "/api/v1/org"


def _csv(filas: list[dict], sep: str = ",") -> bytes:
    out = io.StringIO()
    w = csv.DictWriter(out, fieldnames=NOMBRES_COLUMNAS, delimiter=sep)
    w.writeheader()
    for f in filas:
        w.writerow({c: f.get(c, "") for c in NOMBRES_COLUMNAS})
    return out.getvalue().encode("utf-8")


def _subir(client, nombre: str, contenido: bytes, headers=None):
    return client.post(f"{API}/importacion/vista-previa", files={"archivo": (nombre, contenido)}, headers=headers)


FILAS_OK = [
    {"area": "Conversemos", "tipo_area": "unidad_negocio"},
    {"codigo_puesto": "CON-001", "puesto": "Gerente", "area": "Conversemos",
     "funciones_principales": "Dirigir; Supervisar", "competencias_blandas": "Liderazgo"},
    {"codigo_puesto": "CON-002", "puesto": "Supervisor", "area": "Atención", "area_padre": "Conversemos",
     "reporta_a": "CON-001", "funciones_principales": "Coordinar turnos"},
    # el jefe (CON-002) aparece ANTES en el archivo; el subordinado CON-004 reporta a uno que está DESPUÉS
    {"codigo_puesto": "CON-004", "puesto": "Asesor Senior", "area": "Atención", "reporta_a": "CON-003"},
    {"codigo_puesto": "CON-003", "puesto": "Asesor", "area": "Atención", "reporta_a": "CON-002"},
]


def test_plantilla_descargable(client):
    r = client.get(f"{API}/importacion/plantilla")
    assert r.status_code == 200
    libro = load_workbook(io.BytesIO(r.content))
    assert libro.sheetnames == ["Organigrama", "Instrucciones"]
    assert [c.value for c in libro["Organigrama"][1]] == NOMBRES_COLUMNAS

    r = client.get(f"{API}/importacion/plantilla", params={"formato": "csv"})
    assert r.status_code == 200 and r.content.startswith(b"\xef\xbb\xbfcodigo_puesto")


def test_plantilla_oficial_se_puede_importar_tal_cual(client):
    plantilla = client.get(f"{API}/importacion/plantilla").content
    r = _subir(client, "plantilla.xlsx", plantilla)
    assert r.status_code == 201, r.json()
    assert r.json()["errores"] == []
    assert client.post(f"{API}/importacion/{r.json()['id']}/confirmar").status_code == 200


def test_vista_previa_no_guarda_y_confirmar_aplica(client):
    r = _subir(client, "org.csv", _csv(FILAS_OK))
    assert r.status_code == 201, r.json()
    lote = r.json()
    assert lote["errores"] == []
    assert lote["estado"] == "vista_previa"
    assert lote["resumen"]["puestos_a_crear"] == 4
    assert lote["resumen"]["areas_a_crear"] == ["Atención", "Conversemos"]
    assert client.get(f"{API}/puestos").json()["total"] == 0  # nada guardado todavía

    r = client.post(f"{API}/importacion/{lote['id']}/confirmar")
    assert r.status_code == 200, r.json()
    assert r.json()["estado"] == "confirmado"

    puestos = {p["codigo"]: p for p in client.get(f"{API}/puestos").json()["items"]}
    assert set(puestos) == {"CON-001", "CON-002", "CON-003", "CON-004"}
    assert puestos["CON-004"]["reporta_a_nombre"] == "Asesor"
    assert puestos["CON-001"]["tiene_mof"] is True
    detalle = client.get(f"{API}/puestos/{puestos['CON-001']['id']}").json()
    assert detalle["mof"]["funciones_principales"] == ["Dirigir", "Supervisar"]

    # no se puede confirmar dos veces
    assert client.post(f"{API}/importacion/{lote['id']}/confirmar").status_code == 409


def test_errores_por_fila_y_todo_o_nada(client):
    filas = FILAS_OK + [
        {"codigo_puesto": "CON-001", "puesto": "Duplicado", "area": "Conversemos"},  # fila 7: código repetido
        {"codigo_puesto": "X-1", "puesto": "", "area": "Conversemos"},  # fila 8: puesto vacío
        {"codigo_puesto": "X-2", "puesto": "Yo", "area": "Conversemos", "reporta_a": "X-2"},  # fila 9
        {"codigo_puesto": "X-3", "puesto": "Z", "area": "Conversemos", "reporta_a": "NO-EXISTE"},  # fila 10
        {"codigo_puesto": "X-4", "puesto": "Z", "area": "Conversemos", "estado": "suspendido"},  # fila 11
        {"codigo_puesto": "X-5", "puesto": "Z", "area": "Huérfana", "area_padre": "Inexistente"},  # fila 12
        {"codigo_puesto": "X-6", "puesto": "Z", "area": "Conversemos", "responsabilidades": "algo"},  # fila 13
        {"codigo_puesto": "X-7", "puesto": "Z", "area": "Conversemos", "procesos_mapro": "MAP-99"},  # fila 14
    ]
    r = _subir(client, "org.csv", _csv(filas))
    assert r.status_code == 201
    errores = {(e["fila"], e["columna"]) for e in r.json()["errores"]}
    assert errores == {
        (7, "codigo_puesto"),
        (8, "puesto"),
        (9, "reporta_a"),
        (10, "reporta_a"),
        (11, "estado"),
        (12, "area_padre"),
        (13, "funciones_principales"),
        (14, "procesos_mapro"),
    }
    validez = {f["fila"]: f["valido"] for f in r.json()["filas"]}
    assert validez[3] is True and validez[7] is False

    r2 = client.post(f"{API}/importacion/{r.json()['id']}/confirmar")
    assert r2.status_code == 422
    assert client.get(f"{API}/puestos").json()["total"] == 0  # todo o nada
    assert client.get(f"{API}/areas").json()["total"] == 0


def test_ciclo_en_linea_de_mando_del_archivo(client):
    filas = [
        {"codigo_puesto": "A", "puesto": "A", "area": "X", "reporta_a": "B"},
        {"codigo_puesto": "B", "puesto": "B", "area": "X", "reporta_a": "A"},
    ]
    r = _subir(client, "c.csv", _csv(filas))
    assert {e["columna"] for e in r.json()["errores"]} == {"reporta_a"}


def test_csv_con_punto_y_coma_y_actualizacion(client, estructura):
    filas = [{"codigo_puesto": "MKT-001", "puesto": "Gerente General de Marketing", "area": "Marketing",
              "funciones_principales": "Dirigir; Aprobar"}]
    r = _subir(client, "org.csv", _csv(filas, sep=";"))
    assert r.json()["errores"] == [], r.json()["errores"]
    assert r.json()["filas"][0]["accion"] == "actualizar"
    assert client.post(f"{API}/importacion/{r.json()['id']}/confirmar").status_code == 200
    ger = client.get(f"{API}/puestos/{estructura['ger']['id']}").json()
    assert ger["nombre"] == "Gerente General de Marketing"
    assert ger["mof"]["funciones_principales"] == ["Dirigir", "Aprobar"]
    # el diseñador no estaba en el archivo y no cambia
    assert client.get(f"{API}/puestos/{estructura['disenador']['id']}").json()["reporta_a_puesto_id"] == estructura["ger"]["id"]


def test_confirmar_revalida_contra_la_base(client, estructura):
    r = _subir(client, "o.csv", _csv([{"codigo_puesto": "N-1", "puesto": "Nuevo", "area": "Diseño", "reporta_a": "MKT-002"}]))
    assert r.json()["errores"] == []
    client.delete(f"{API}/puestos/{estructura['disenador']['id']}")  # el jefe desaparece entre vista previa y confirmación
    assert client.post(f"{API}/importacion/{r.json()['id']}/confirmar").status_code == 422


def test_archivo_invalido(client):
    assert _subir(client, "x.pdf", b"%PDF").status_code == 422
    assert _subir(client, "x.xlsx", b"no es excel").status_code == 422
    r = _subir(client, "x.csv", b"nombre,otra\nA,B\n")
    assert r.status_code == 422
    assert {d["columna"] for d in r.json()["error"]["detalles"]} == {"codigo_puesto", "puesto", "area"}


def test_lote_de_otra_empresa_404(client, B):
    lote = _subir(client, "org.csv", _csv(FILAS_OK)).json()
    assert client.get(f"{API}/importacion/{lote['id']}", headers=B).status_code == 404
    assert client.post(f"{API}/importacion/{lote['id']}/confirmar", headers=B).status_code == 404


def test_exportar_e_importar_ida_y_vuelta(client, estructura, B):
    client.post(f"{API}/areas", json={"nombre": "Sin puestos", "area_padre_id": estructura["mkt"]["id"]})

    r = client.get(f"{API}/exportacion", params={"formato": "xlsx"})
    assert r.status_code == 200
    hoja = load_workbook(io.BytesIO(r.content))["Organigrama"]
    filas = [[c.value for c in fila] for fila in hoja.iter_rows()]
    assert filas[0] == NOMBRES_COLUMNAS
    codigos = [f[0] for f in filas[1:]]
    assert "MKT-001" in codigos and "MKT-002" in codigos
    assert any(f[2] == "Sin puestos" for f in filas[1:])

    r = client.get(f"{API}/exportacion", params={"formato": "csv"})
    assert r.status_code == 200
    texto = r.content.decode("utf-8-sig")
    assert "Diseñar flyers" in texto

    # el archivo exportado por A se importa en la empresa B y reproduce la estructura
    lote = _subir(client, "export.csv", r.content, headers=B).json()
    assert lote["errores"] == [], lote["errores"]
    assert client.post(f"{API}/importacion/{lote['id']}/confirmar", headers=B).status_code == 200
    assert client.get(f"{API}/puestos", headers=B).json()["total"] == 2
    assert client.get(f"{API}/areas", headers=B).json()["total"] == 3

    # y re-importarlo en A no cambia nada (solo actualizaciones)
    lote = _subir(client, "export.xlsx", client.get(f"{API}/exportacion").content).json()
    assert lote["errores"] == []
    assert lote["resumen"]["puestos_a_crear"] == 0 and lote["resumen"]["puestos_a_actualizar"] == 2


def test_excel_generado(client):
    contenido = a_xlsx([["P-1", "Puesto 1", "Área 1", "", "unidad_negocio", "", "activo", "", "Hacer", "", "", "", "", ""]])
    r = _subir(client, "a.xlsx", contenido)
    assert r.status_code == 201 and r.json()["errores"] == []
