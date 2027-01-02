"""Pruebas S6-A6: importar un perfil de puesto (MOF) desde Word con vista previa y confirmación."""
import io
import zipfile

from docx import Document
from sqlalchemy import select

from app.modules.org_mof.models import Puesto, PuestoMOF

API = "/api/v1/org"
MIME_DOCX = "application/vnd.openxmlformats-officedocument.wordprocessingml.document"


def _docx(armar) -> bytes:
    doc = Document()
    armar(doc)
    out = io.BytesIO()
    doc.save(out)
    return out.getvalue()


def _subir(client, contenido: bytes, nombre: str = "perfil.docx"):
    return client.post(f"{API}/importacion/vista-previa", files={"archivo": (nombre, contenido)})


def _puesto(SessionTest, codigo):
    with SessionTest() as db:
        p = db.scalar(select(Puesto).where(Puesto.codigo == codigo))
        mof = db.scalar(select(PuestoMOF).where(PuestoMOF.puesto_id == p.id)) if p else None
        return p, mof


def test_plantilla_word_se_importa_tal_cual(client, SessionTest):
    r = client.get(f"{API}/importacion/plantilla", params={"formato": "docx"})
    assert r.status_code == 200 and r.headers["content-type"] == MIME_DOCX
    assert 'plantilla_perfil_puesto.docx' in r.headers["content-disposition"]

    lote = _subir(client, r.content, "plantilla_perfil_puesto.docx").json()
    assert lote["formato"] == "docx" and lote["estado"] == "vista_previa" and lote["errores"] == []
    datos = lote["filas"][0]["datos"]
    assert datos["codigo_puesto"] == "COM-100" and datos["puesto"] == "Ejecutivo Comercial" and datos["area"] == "Comercial"
    assert lote["resumen"]["puestos_a_crear"] == 1 and lote["resumen"]["areas_a_crear"] == ["Comercial"]
    doc = lote["resumen"]["documento"]
    assert doc["secciones_detectadas"] == ["mision", "funciones_principales", "responsabilidades", "competencias_blandas",
                                          "requisitos_minimos", "requisitos_deseables", "procesos_mapro"]
    assert _puesto(SessionTest, "COM-100")[0] is None  # la vista previa no guarda nada

    r = client.post(f"{API}/importacion/{lote['id']}/confirmar")
    assert r.status_code == 200 and r.json()["estado"] == "confirmado"
    puesto, mof = _puesto(SessionTest, "COM-100")
    assert puesto.nombre == "Ejecutivo Comercial" and mof.version == 1
    assert mof.funciones_principales == ["Prospectar clientes corporativos", "Presentar propuestas comerciales", "Registrar oportunidades en el CRM"]
    assert mof.mision.startswith("Captar y fidelizar") and mof.requisitos_deseables == ["Inglés intermedio", "Manejo de CRM"]


def test_formato_libre_parrafos_titulos_numerados_y_tabla(client, estructura):
    def armar(doc):
        doc.add_paragraph("MANUAL DE ORGANIZACIÓN Y FUNCIONES 2026")  # se ignora
        doc.add_paragraph("CÓDIGO: MKT-010")
        doc.add_paragraph("Denominación del puesto: Analista de Contenidos")
        doc.add_paragraph("Área: Diseño")
        doc.add_paragraph("Jefe inmediato: Diseñador Gráfico")  # nombre del jefe, no código
        doc.add_heading("1. MISIÓN DEL PUESTO", level=2)
        doc.add_paragraph("Planificar contenidos para los canales de la unidad.")
        doc.add_heading("2. FUNCIONES", level=2)
        doc.add_paragraph("1) Redactar publicaciones")
        doc.add_paragraph("2) Revisar textos; corregir estilo")
        doc.add_paragraph("Competencias: Creatividad")  # sección y valor en el mismo párrafo
        doc.add_paragraph("REQUISITOS MÍNIMOS")
        tabla = doc.add_table(rows=3, cols=2)
        for fila, (n, req) in zip(tabla.rows, [("N°", "Requisito"), ("1", "Bachiller en Comunicación"), ("2", "1 año de experiencia")]):
            fila.cells[0].text, fila.cells[1].text = n, req

    lote = _subir(client, _docx(armar)).json()
    assert lote["errores"] == [], lote["errores"]
    d = lote["filas"][0]["datos"]
    assert (d["codigo_puesto"], d["puesto"], d["area"]) == ("MKT-010", "Analista de Contenidos", "Diseño")
    assert d["reporta_a"] == "MKT-002"  # nombre convertido a código
    assert d["mision"] == "Planificar contenidos para los canales de la unidad."
    assert d["funciones_principales"].split("\n") == ["Redactar publicaciones", "Revisar textos, corregir estilo"]
    assert d["competencias_blandas"] == "Creatividad"
    assert d["requisitos_minimos"].split("\n") == ["Bachiller en Comunicación", "1 año de experiencia"]
    assert lote["resumen"]["documento"]["parrafos_ignorados"] == 1
    assert lote["filas"][0]["accion"] == "crear"
    assert client.post(f"{API}/importacion/{lote['id']}/confirmar").status_code == 200


def test_actualiza_puesto_existente_sin_borrar_jefe_ni_area(client, estructura, SessionTest):
    antes, mof_antes = _puesto(SessionTest, "MKT-002")
    assert mof_antes.version == 1 and antes.reporta_a_puesto_id == estructura["ger"]["id"]

    def armar(doc):
        doc.add_paragraph("Puesto: Diseñador Gráfico")  # sin código, área ni jefe
        doc.add_heading("Funciones principales", level=1)
        doc.add_paragraph("Diseñar piezas para redes", style="List Bullet")
        doc.add_paragraph("Adaptar piezas a cada formato", style="List Bullet")

    lote = _subir(client, _docx(armar)).json()
    assert lote["errores"] == []
    d = lote["filas"][0]["datos"]
    assert (d["codigo_puesto"], d["area"], d["reporta_a"], d["estado"]) == ("MKT-002", "Diseño", "MKT-001", "activo")
    assert lote["filas"][0]["accion"] == "actualizar" and lote["resumen"]["puestos_a_actualizar"] == 1
    assert "MKT-002" in lote["resumen"]["documento"]["avisos"][0]

    assert client.post(f"{API}/importacion/{lote['id']}/confirmar").status_code == 200
    despues, mof = _puesto(SessionTest, "MKT-002")
    assert mof.version == 2 and mof.funciones_principales == ["Diseñar piezas para redes", "Adaptar piezas a cada formato"]
    assert despues.reporta_a_puesto_id == estructura["ger"]["id"] and despues.area_id == estructura["dis"]["id"]


def test_errores_del_documento_se_ven_en_la_vista_previa_y_no_se_confirma(client, estructura, SessionTest):
    def armar(doc):
        doc.add_paragraph("Puesto: Analista Nuevo")  # puesto nuevo sin código
        doc.add_paragraph("Área: Diseño")
        doc.add_heading("Requisitos mínimos", level=1)  # MOF sin funciones
        doc.add_paragraph("Bachiller", style="List Bullet")

    lote = _subir(client, _docx(armar)).json()
    columnas = {e["columna"] for e in lote["errores"]}
    assert {"codigo_puesto", "funciones_principales"} <= columnas
    assert "Código del puesto" in lote["resumen"]["documento"]["avisos"][0]
    r = client.post(f"{API}/importacion/{lote['id']}/confirmar")
    assert r.status_code == 422
    with SessionTest() as db:
        assert db.scalar(select(Puesto).where(Puesto.nombre == "Analista Nuevo")) is None


def test_archivos_invalidos(client):
    assert "guarde el documento como .docx" in _subir(client, b"\xd0\xcf\x11\xe0 binario", "mof.doc").json()["error"]["mensaje"]
    assert _subir(client, b"no es un zip").status_code == 422
    zip_sin_word = io.BytesIO()
    with zipfile.ZipFile(zip_sin_word, "w") as z:
        z.writestr("otra/cosa.xml", "<x/>")
    r = _subir(client, zip_sin_word.getvalue())
    assert r.status_code == 422 and "Word .docx" in r.json()["error"]["mensaje"]
    r = _subir(client, _docx(lambda doc: None))
    assert r.status_code == 422 and "plantilla Word" in r.json()["error"]["mensaje"]


def test_zip_que_crece_al_descomprimir_se_rechaza(client):
    bomba = io.BytesIO()
    with zipfile.ZipFile(bomba, "w", compression=zipfile.ZIP_DEFLATED) as z:
        z.writestr("word/document.xml", "<x/>")
        z.writestr("word/relleno.bin", b"\0" * (60 * 1024 * 1024))
    contenido = bomba.getvalue()
    assert len(contenido) < 1024 * 1024  # pequeño comprimido
    r = _subir(client, contenido)
    assert r.status_code == 422 and "descomprimirlo" in r.json()["error"]["mensaje"]
