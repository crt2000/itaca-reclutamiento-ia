"""S6-A6: importación de un perfil de puesto (MOF) desde Word (.docx).

Un documento = un puesto. El documento se convierte en UNA fila con las mismas columnas de la
plantilla Excel; después se usa el mismo flujo que Excel/CSV (`analizar`, vista previa, confirmar
"todo o nada"). Así las reglas de validación son las mismas para los tres formatos.

Cómo se lee el documento (en orden, párrafos y tablas):
- Datos generales: filas de tabla "Etiqueta | valor" o párrafos "Etiqueta: valor"
  (Código del puesto, Puesto, Área, Área superior, Reporta a, ...).
- Secciones: un título reconocido ("Misión del puesto", "Funciones principales", "Requisitos mínimos"...)
  abre la sección; las viñetas o párrafos siguientes son sus elementos, hasta el próximo título.
- Lo que no se reconoce se ignora y se informa en la vista previa (`resumen.documento`).
"""
import io
import re
import unicodedata
import uuid
import zipfile

from docx import Document
from docx.table import Table
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.errors import BusinessRule
from app.modules.org_mof.models import Area, Puesto

MAX_DESCOMPRIMIDO = 50 * 1024 * 1024  # protege contra archivos zip que crecen al descomprimirse

# Etiquetas de datos generales (normalizadas: sin tildes, minúsculas) -> columna de la plantilla
DATOS = {
    "codigo_puesto": ("codigo", "codigo del puesto", "codigo de puesto", "codigo del cargo"),
    "puesto": ("puesto", "nombre del puesto", "cargo", "nombre del cargo", "denominacion", "denominacion del puesto"),
    "area": ("area", "area del puesto", "unidad organica", "area / unidad"),
    "area_padre": ("area superior", "area padre", "unidad de negocio", "gerencia"),
    "tipo_area": ("tipo de area", "tipo area"),
    "reporta_a": ("reporta a", "jefe inmediato", "jefe directo", "supervisor inmediato"),
    "estado": ("estado", "estado del puesto"),
}
# Títulos de sección -> campo del MOF
SECCIONES = {
    "mision": ("mision", "mision del puesto", "objetivo", "objetivo del puesto", "proposito", "proposito del puesto"),
    "funciones_principales": ("funciones", "funciones principales", "funciones del puesto", "funciones especificas"),
    "responsabilidades": ("responsabilidades", "responsabilidades del puesto"),
    "competencias_blandas": ("competencias", "competencias blandas", "habilidades blandas", "competencias conductuales"),
    "requisitos_minimos": ("requisitos", "requisitos minimos", "requisitos del puesto", "perfil minimo"),
    "requisitos_deseables": ("requisitos deseables", "deseables", "deseable"),
    "procesos_mapro": ("procesos", "procesos mapro", "procesos del mapro"),
    "_generales": ("datos generales", "identificacion del puesto", "datos del puesto"),
}
ETIQUETA_DATO = {sin: col for col, sinonimos in DATOS.items() for sin in sinonimos}
ETIQUETA_SECCION = {sin: campo for campo, sinonimos in SECCIONES.items() for sin in sinonimos}

NUMERACION = re.compile(r"^\s*(?:[ivxlc]+|\d+(?:\.\d+)*|[a-z])\s*[.)\-–]\s+", re.IGNORECASE)
VINETA = re.compile(r"^\s*(?:[•●▪◦○■·*\-–—]|\(?\d+[.)]|\(?[a-z][.)])\s+", re.IGNORECASE)
CABECERA_TABLA = {"n", "no", "nro", "n°", "item", "#"}


def normalizar(texto: str) -> str:
    texto = unicodedata.normalize("NFKD", texto or "").encode("ascii", "ignore").decode().lower()
    texto = NUMERACION.sub("", texto)
    return " ".join(texto.replace("º", "").strip().rstrip(":").split())


def _item(texto: str) -> str:
    # ';' es el separador de listas de la plantilla: dentro de un elemento se cambia por ','.
    return VINETA.sub("", texto).strip().replace(";", ",")


def _validar_docx(nombre: str, contenido: bytes) -> None:
    if len(contenido) > settings.import_max_bytes:
        raise BusinessRule(f"El archivo supera {settings.import_max_bytes // (1024 * 1024)} MB")
    try:
        with zipfile.ZipFile(io.BytesIO(contenido)) as z:
            if "word/document.xml" not in z.namelist():
                raise BusinessRule("El archivo no es un Word .docx válido")
            if sum(i.file_size for i in z.infolist()) > MAX_DESCOMPRIMIDO:
                raise BusinessRule("El documento es demasiado grande al descomprimirlo")
    except zipfile.BadZipFile as exc:
        raise BusinessRule("El archivo no es un Word .docx válido. Si es .doc, guárdelo como .docx") from exc


class _Lector:
    def __init__(self):
        self.datos = {col: "" for col in DATOS}
        self.secciones: dict[str, list[str]] = {}
        self.actual: str | None = None
        self.ignorados: list[str] = []

    def _abrir(self, campo: str) -> None:
        self.actual = campo
        if not campo.startswith("_"):
            self.secciones.setdefault(campo, [])

    def _agregar(self, texto: str) -> None:
        item = _item(texto)
        if item:
            self.secciones[self.actual].append(item)

    def linea(self, texto: str) -> None:
        texto = (texto or "").strip()
        if not texto:
            return
        etiqueta, sep, valor = texto.partition(":")
        clave = normalizar(etiqueta)
        if sep and clave in ETIQUETA_DATO and valor.strip():
            self.datos[ETIQUETA_DATO[clave]] = valor.strip()
            return
        if sep and clave in ETIQUETA_SECCION:  # "Misión: texto" en un solo párrafo
            self._abrir(ETIQUETA_SECCION[clave])
            if valor.strip() and self.actual and not self.actual.startswith("_"):
                self._agregar(valor)
            return
        if normalizar(texto) in ETIQUETA_SECCION:
            self._abrir(ETIQUETA_SECCION[normalizar(texto)])
            return
        if self.actual and not self.actual.startswith("_"):
            self._agregar(texto)
        else:
            self.ignorados.append(texto)

    def tabla(self, tabla: Table) -> None:
        for fila in tabla.rows:
            celdas, vistas = [], set()
            for celda in fila.cells:  # las celdas combinadas se repiten: se toma cada una una vez
                if id(celda._tc) not in vistas:
                    vistas.add(id(celda._tc))
                    celdas.append(celda)
            textos = [c.text.strip() for c in celdas]
            if not any(textos):
                continue
            clave = normalizar(textos[0])
            if clave in CABECERA_TABLA:  # fila de cabecera "N° | Requisito"
                continue
            if len(celdas) >= 2 and clave in ETIQUETA_DATO:
                self.datos[ETIQUETA_DATO[clave]] = " ".join(t for t in textos[1:] if t)
            elif clave in ETIQUETA_SECCION:  # "Funciones | 1. ... 2. ..." en la misma fila
                self._abrir(ETIQUETA_SECCION[clave])
                for celda in celdas[1:]:
                    for p in celda.paragraphs:
                        self.linea(p.text)
            elif self.actual and not self.actual.startswith("_"):
                # Tabla dentro de una sección: se toma la última celda con texto que no sea un número ni cabecera.
                utiles = [t for t in textos if t and not t.rstrip(".").isdigit() and normalizar(t) not in CABECERA_TABLA]
                if utiles and normalizar(utiles[-1]) not in ETIQUETA_SECCION:
                    self._agregar(utiles[-1])
            else:
                self.ignorados.append(" | ".join(t for t in textos if t))


def leer_docx(nombre: str, contenido: bytes) -> tuple[list[dict], dict]:
    _validar_docx(nombre, contenido)
    try:
        documento = Document(io.BytesIO(contenido))
    except Exception as exc:  # documento dañado
        raise BusinessRule("No se pudo leer el documento Word") from exc
    lector = _Lector()
    for bloque in documento.iter_inner_content():
        if isinstance(bloque, Table):
            lector.tabla(bloque)
        else:
            lector.linea(bloque.text)

    datos = dict(lector.datos)
    secciones = lector.secciones
    datos["mision"] = " ".join(secciones.get("mision", []))
    for campo in ("funciones_principales", "responsabilidades", "competencias_blandas",
                  "requisitos_minimos", "requisitos_deseables", "procesos_mapro"):
        datos[campo] = "\n".join(secciones.get(campo, []))
    if not any(datos.values()):
        raise BusinessRule("No se encontraron datos del puesto. Use la plantilla Word (GET /org/importacion/plantilla?formato=docx)")
    info = {
        "secciones_detectadas": [c for c in SECCIONES if c in secciones],
        "parrafos_ignorados": len(lector.ignorados),
        "ejemplos_ignorados": [t[:120] for t in lector.ignorados[:5]],
        "avisos": [],
    }
    return [{"fila": 1, "datos": datos}], info


def completar(db: Session, tenant_id: uuid.UUID, filas: list[dict], info: dict) -> None:
    """Completa la fila con lo que ya existe en la base, para que un MOF en Word no borre datos.

    - Sin código: si hay un único puesto con ese nombre, se usa su código (se actualiza ese puesto).
    - Puesto existente: área, jefe y estado vacíos en el Word conservan los valores actuales
      (en Excel, un 'reporta_a' vacío quita el jefe; en un MOF en Word suele faltar ese dato).
    - 'Reporta a' con el NOMBRE del jefe: si es único, se cambia por su código.
    """
    puestos = db.scalars(select(Puesto).where(Puesto.tenant_id == tenant_id)).all()
    por_codigo = {p.codigo.lower(): p for p in puestos}
    por_id = {p.id: p for p in puestos}
    por_nombre: dict[str, list[Puesto]] = {}
    for p in puestos:
        por_nombre.setdefault(normalizar(p.nombre), []).append(p)

    for fila in filas:
        d = fila["datos"]
        existente = por_codigo.get(d["codigo_puesto"].lower()) if d["codigo_puesto"] else None
        if not d["codigo_puesto"] and d["puesto"]:
            iguales = por_nombre.get(normalizar(d["puesto"]), [])
            if len(iguales) == 1:
                existente = iguales[0]
                d["codigo_puesto"] = existente.codigo
                info["avisos"].append(f"Sin código en el documento: se actualizará el puesto existente {existente.codigo}")
            elif len(iguales) > 1:
                info["avisos"].append(f"Hay {len(iguales)} puestos llamados '{d['puesto']}': agregue 'Código del puesto' al documento")
            else:
                info["avisos"].append("Puesto nuevo: agregue 'Código del puesto' al documento (ej. MKT-010)")
        if existente:
            if not d["area"]:
                area = db.scalar(select(Area).where(Area.tenant_id == tenant_id, Area.id == existente.area_id))
                d["area"] = area.nombre if area else ""
            if not d["reporta_a"] and existente.reporta_a_puesto_id in por_id:
                d["reporta_a"] = por_id[existente.reporta_a_puesto_id].codigo
            if not d["estado"]:
                d["estado"] = existente.estado
        if d["reporta_a"] and d["reporta_a"].lower() not in por_codigo:
            jefes = por_nombre.get(normalizar(d["reporta_a"]), [])
            if len(jefes) == 1:
                d["reporta_a"] = jefes[0].codigo


def plantilla_docx() -> bytes:
    """Plantilla Word con un ejemplo completo que se puede importar tal cual."""
    doc = Document()
    doc.add_heading("Perfil de puesto (MOF)", level=0)
    ayuda = doc.add_paragraph(
        "Una ficha por documento. Reemplace los datos de ejemplo y no cambie los títulos de las secciones. "
        "Cada viñeta es un elemento de la lista. 'Reporta a' acepta el código o el nombre del jefe. "
        "En 'Procesos MAPRO' (opcional) escriba una viñeta por proceso con su código y rol, por ejemplo MAP-01 responsable "
        "separados por dos puntos."
    )
    ayuda.runs[0].italic = True
    doc.add_heading("Datos generales", level=1)
    datos = [
        ("Código del puesto", "COM-100"),
        ("Puesto", "Ejecutivo Comercial"),
        ("Área", "Comercial"),
        ("Área superior", ""),
        ("Tipo de área", "unidad_negocio"),
        ("Reporta a", ""),
        ("Estado", "activo"),
    ]
    tabla = doc.add_table(rows=0, cols=2)
    tabla.style = "Table Grid"
    for etiqueta, valor in datos:
        celdas = tabla.add_row().cells
        celdas[0].text, celdas[1].text = etiqueta, valor
    doc.add_heading("Misión del puesto", level=1)
    doc.add_paragraph("Captar y fidelizar clientes corporativos para cumplir la meta comercial de la unidad.")
    secciones = [
        ("Funciones principales", ["Prospectar clientes corporativos", "Presentar propuestas comerciales", "Registrar oportunidades en el CRM"]),
        ("Responsabilidades", ["Cumplimiento de la cuota mensual", "Calidad de la información de clientes"]),
        ("Competencias blandas", ["Comunicación efectiva", "Orientación a resultados", "Negociación"]),
        ("Requisitos mínimos", ["Bachiller en Administración, Marketing o afines", "2 años de experiencia en ventas B2B"]),
        ("Requisitos deseables", ["Inglés intermedio", "Manejo de CRM"]),
    ]
    for titulo, items in secciones:
        doc.add_heading(titulo, level=1)
        for item in items:
            doc.add_paragraph(item, style="List Bullet")
    doc.add_heading("Procesos MAPRO", level=1)
    salida = io.BytesIO()
    doc.save(salida)
    return salida.getvalue()
