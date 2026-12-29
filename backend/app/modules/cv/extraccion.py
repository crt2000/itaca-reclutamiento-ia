"""S8-1: valida el archivo del CV y separa el texto visible del texto oculto.

Texto oculto = lo que una persona no ve al abrir el CV: blanco sobre blanco, tamaño mínimo, marcado como oculto,
modo invisible o fuera de la página. Límite conocido: en PDF no se revisa el color dentro de formularios (XObject)
ni el texto tapado por una imagen; a ese texto igual se le aplica el filtro de instrucciones (`limpieza`).
"""
import io
import zipfile
from dataclasses import dataclass

from docx import Document
from docx.oxml.ns import qn
from pypdf import PdfReader
from pypdf.generic import ContentStream, NameObject

from app.core.config import settings
from app.core.errors import AppError, BusinessRule

MAX_DESCOMPRIMIDO = 50 * 1024 * 1024
MAX_PAGINAS = 20
MAX_TEXTO = 100_000
TAMANO_MINIMO = 3  # puntos
BLANCO = 0.95


class ArchivoGrande(AppError):
    status_code = 413
    codigo = 'archivo_grande'


@dataclass(frozen=True)
class Texto:
    visible: str
    oculto: str


def validar_archivo(contenido: bytes) -> str:
    """RN-POS-03: devuelve 'pdf' o 'docx' según el contenido real, no la extensión."""
    if len(contenido) > settings.import_max_bytes:
        raise ArchivoGrande(f'El CV pesa más de {settings.import_max_bytes // (1024 * 1024)} MB.')
    if contenido.startswith(b'%PDF-'):
        return 'pdf'
    if contenido.startswith(b'PK'):
        try:
            with zipfile.ZipFile(io.BytesIO(contenido)) as z:
                if 'word/document.xml' in z.namelist():
                    if sum(i.file_size for i in z.infolist()) > MAX_DESCOMPRIMIDO:
                        raise BusinessRule('El CV es demasiado grande al descomprimirlo.')
                    return 'docx'
        except zipfile.BadZipFile:
            pass
    raise BusinessRule('El CV debe ser un archivo PDF o Word (.docx) válido.', [{'campo': 'cv', 'motivo': 'tipo de archivo'}])


def extraer(contenido: bytes) -> Texto:
    lector = {'pdf': _leer_pdf, 'docx': _leer_docx}[validar_archivo(contenido)]
    try:
        visible, oculto = lector(contenido)
    except AppError:
        raise
    except Exception as exc:  # archivo dañado o que supera los límites de la librería
        raise BusinessRule('No se pudo leer el CV. El archivo puede estar dañado.', [{'campo': 'cv', 'motivo': 'ilegible'}]) from exc
    return Texto(visible[:MAX_TEXTO], oculto[:MAX_TEXTO])


# ---------- Word ----------
def _sombreado(elemento) -> bool:
    """Hay un color de fondo distinto de blanco en el texto, el párrafo o la celda."""
    while elemento is not None:
        for propiedades in ('w:rPr', 'w:pPr', 'w:tcPr', 'w:tblPr'):
            sombra = elemento.find(f'{qn(propiedades)}/{qn("w:shd")}')
            if sombra is not None and (sombra.get(qn('w:fill')) or 'auto').upper() not in ('AUTO', 'FFFFFF'):
                return True
        elemento = elemento.getparent()
    return False


def _propiedad(run, estilos, nombre):
    """Valor de una propiedad del texto: la directa o la heredada de los estilos."""
    parrafo = next(run.iterancestors(qn('w:p')), None)
    propias = [run.find(qn('w:rPr'))]
    ids = []
    for origen, ruta in ((run, 'w:rPr/w:rStyle'), (parrafo, 'w:pPr/w:pStyle')):
        nodo = origen.find('/'.join(qn(x) for x in ruta.split('/'))) if origen is not None else None
        if nodo is not None:
            ids.append(nodo.get(qn('w:val')))
    for estilo in ids:
        vistos = set()
        while estilo in estilos and estilo not in vistos:
            vistos.add(estilo)
            propias.append(estilos[estilo].find(qn('w:rPr')))
            base = estilos[estilo].find(qn('w:basedOn'))
            estilo = base.get(qn('w:val')) if base is not None else None
    for rpr in propias:
        nodo = rpr.find(qn(nombre)) if rpr is not None else None
        if nodo is not None:
            return nodo.get(qn('w:val'), 'true')
    return None


def _run_oculto(run, estilos) -> bool:
    if (_propiedad(run, estilos, 'w:vanish') or 'false') not in ('false', '0', 'off'):
        return True
    tamano = _propiedad(run, estilos, 'w:sz')  # en medios puntos
    if tamano and tamano.isdigit() and int(tamano) < TAMANO_MINIMO * 2:
        return True
    color = _propiedad(run, estilos, 'w:color') or ''
    if len(color) == 6 and all(int(color[i:i + 2], 16) >= 255 * BLANCO for i in (0, 2, 4)):
        # Sobre un cuadro de texto puede haber un fondo de color que no está en el párrafo: ahí no se marca.
        return not _sombreado(run) and next(run.iterancestors(qn('w:txbxContent')), None) is None
    return False


def _texto_run(run) -> str:
    partes = []
    for hijo in run:
        if hijo.tag == qn('w:t'):
            partes.append(hijo.text or '')
        elif hijo.tag == qn('w:tab'):
            partes.append('\t')
        elif hijo.tag in (qn('w:br'), qn('w:cr')):
            partes.append('\n')
    return ''.join(partes)


def _leer_docx(contenido: bytes) -> tuple[str, str]:
    documento = Document(io.BytesIO(contenido))
    estilos = {e.get(qn('w:styleId')): e for e in documento.styles.element.iter(qn('w:style'))}
    visible, oculto = [], []

    def parrafo(p):
        lineas = {False: '', True: ''}
        for run in p.iter(qn('w:r')):
            # Un cuadro de texto está dentro de un párrafo: sus textos se leen con su propio párrafo.
            if next(run.iterancestors(qn('w:p'))) is p:
                lineas[_run_oculto(run, estilos)] += _texto_run(run)
        oculto.append(lineas[True])
        return lineas[False]

    leidos = set()
    respaldo = '{http://schemas.openxmlformats.org/markup-compatibility/2006}Fallback'
    for nodo in documento.element.body.iter(qn('w:tr'), qn('w:p')):
        if nodo in leidos or next(nodo.iterancestors(respaldo), None) is not None:
            continue
        if nodo.tag == qn('w:p'):
            visible.append(parrafo(nodo))
            continue
        celdas = [[p for p in tc.iter(qn('w:p'))] for tc in nodo.findall(qn('w:tc'))]
        if len(celdas) > 1 and all(len(c) == 1 for c in celdas):  # fila "Cargo | Empresa | Periodo"
            visible.append(' | '.join(filter(None, (parrafo(c[0]).strip() for c in celdas))))
            leidos.update(c[0] for c in celdas)
    return '\n'.join(visible), '\n'.join(o for o in oculto if o.strip())


# ---------- PDF ----------
IDENTIDAD = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
MOSTRAR = (b'Tj', b'TJ', b"'", b'"')
RELLENAR = (b'f', b'F', b'f*', b'B', b'B*', b'b', b'b*')
COLOR = {b'g': 1, b'rg': 3, b'k': 4}


def _por(m, n):
    return (m[0] * n[0] + m[1] * n[2], m[0] * n[1] + m[1] * n[3], m[2] * n[0] + m[3] * n[2], m[2] * n[1] + m[3] * n[3],
            m[4] * n[0] + m[5] * n[2] + n[4], m[4] * n[1] + m[5] * n[3] + n[5])


def _punto(m, x, y):
    return x * m[0] + y * m[2] + m[4], x * m[1] + y * m[3] + m[5]


def _caja(m, x, y, ancho, alto):
    puntos = [_punto(m, a, b) for a in (x, x + ancho) for b in (y, y + alto)]
    return min(p[0] for p in puntos), min(p[1] for p in puntos), max(p[0] for p in puntos), max(p[1] for p in puntos)


def _es_blanco(operador, valores) -> bool:
    valores = [float(v) for v in valores]
    if operador == b'k':
        return all(v <= 1 - BLANCO for v in valores)
    return all(v >= BLANCO for v in valores)


def _operaciones_ocultas(operaciones, pagina) -> set[int]:
    """Índices de las operaciones que escriben texto que no se ve."""
    ocultas, fondos, pila, rectangulos = set(), [], [], []
    estado = {'ctm': IDENTIDAD, 'blanco': False, 'modo': 0, 'tamano': 12.0, 'interlinea': 0.0}
    linea = matriz = IDENTIDAD
    for i, (valores, op) in enumerate(operaciones):
        if op == b'q':
            pila.append(dict(estado))
        elif op == b'Q' and pila:
            estado = pila.pop()
        elif op == b'cm':
            estado['ctm'] = _por(tuple(map(float, valores)), estado['ctm'])
        elif op in COLOR or (op in (b'sc', b'scn') and len(valores) in (1, 3, 4) and all(isinstance(v, (int, float)) for v in valores)):
            estado['blanco'] = _es_blanco(op if op in COLOR else {1: b'g', 3: b'rg', 4: b'k'}[len(valores)], valores)
        elif op in (b'cs', b'gs', b'sh'):
            if op == b'sh':
                fondos.append(tuple(map(float, pagina.mediabox)))
            elif op == b'cs':
                estado['blanco'] = False
        elif op == b're':
            rectangulos.append(_caja(estado['ctm'], *map(float, valores)))
        elif op in RELLENAR or op in (b'S', b's', b'n'):
            if op in RELLENAR:
                # Un fondo blanco tapa los anteriores; uno de color hace visible el texto blanco.
                fondos += [(*r, not estado['blanco']) for r in rectangulos]
            rectangulos = []
        elif op == b'Do':  # imagen o formulario: puede ser el fondo de una cabecera
            fondos.append((*_caja(estado['ctm'], 0, 0, 1, 1), True))
        elif op == b'BT':
            linea = matriz = IDENTIDAD
        elif op == b'Tr':
            estado['modo'] = int(valores[0])
        elif op == b'Tf':
            estado['tamano'] = float(valores[1])
        elif op == b'TL':
            estado['interlinea'] = float(valores[0])
        elif op == b'Tm':
            linea = matriz = tuple(map(float, valores))
        elif op in (b'Td', b'TD'):
            x, y = map(float, valores)
            if op == b'TD':
                estado['interlinea'] = -y
            linea = matriz = _por((1, 0, 0, 1, x, y), linea)
        if op in (b'T*', b"'", b'"'):
            linea = matriz = _por((1, 0, 0, 1, 0, -estado['interlinea']), linea)
        if op in MOSTRAR:
            m = _por(matriz, estado['ctm'])
            x, y = _punto(m, 0, 0)
            alto = abs(estado['tamano']) * (m[2] ** 2 + m[3] ** 2) ** 0.5
            izq, abajo, der, arriba = map(float, pagina.mediabox)
            sobre_color = False
            for fondo in fondos:
                if fondo[0] - 1 <= x <= fondo[2] + 1 and fondo[1] - 1 <= y + alto / 3 <= fondo[3] + 1:
                    sobre_color = fondo[4] if len(fondo) == 5 else True
            if (estado['modo'] in (3, 7) or alto < TAMANO_MINIMO or not (izq <= x <= der and abajo - alto <= y <= arriba)
                    or (estado['blanco'] and not sobre_color)):
                ocultas.add(i)
    return ocultas


def _leer_pdf(contenido: bytes) -> tuple[str, str]:
    pdf = PdfReader(io.BytesIO(contenido))
    if pdf.is_encrypted and not pdf.decrypt(''):
        raise BusinessRule('El CV tiene contraseña. Sube una versión sin contraseña.', [{'campo': 'cv', 'motivo': 'contraseña'}])
    if len(pdf.pages) > MAX_PAGINAS:
        raise BusinessRule(f'El CV tiene más de {MAX_PAGINAS} páginas.', [{'campo': 'cv', 'motivo': 'páginas'}])
    visible, oculto = [], []
    for pagina in pdf.pages:
        original = pagina.get_contents()
        if original is None:
            continue
        operaciones = list(ContentStream(original, pdf).operations)
        ocultas = _operaciones_ocultas(operaciones, pagina)

        def texto(quitar):
            flujo = ContentStream(None, pdf)
            flujo.operations = [o for i, o in enumerate(operaciones) if not (o[1] in MOSTRAR and (i in ocultas) == quitar)]
            pagina[NameObject('/Contents')] = flujo
            return pagina.extract_text()

        visible.append(texto(quitar=True))
        if ocultas:
            oculto.append(texto(quitar=False))
    return '\n'.join(visible), '\n'.join(o for o in oculto if o.strip())
