"""S7-1: pieza gráfica (PNG) de la convocatoria con el logo y el color de la empresa.

La marca sale de la configuración por empresa, clave `marca` (hereda de la base):
    {"color_primario": "#1F4E79", "logo_base64": "<PNG o JPG en base64>"}
Sin logo se escribe el nombre de la empresa. No usa servicios externos.
"""
import base64
import binascii
import io
import re
from dataclasses import dataclass, field
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont, UnidentifiedImageError

from app.core.errors import BusinessRule

FORMATOS = {'cuadrada': (1080, 1080), 'historia': (1080, 1920), 'horizontal': (1200, 627)}
ESCALAS = {'cuadrada': 1, 'historia': 1.25, 'horizontal': 0.72}  # tamaño del texto según el espacio
COLOR_BASE = '#1F4E79'
LOGO_MAX_BYTES = 1024 * 1024
LOGO_MAX_PIXELES = 4000 * 4000
FUENTES = Path(__file__).parent / 'fuentes'
OSCURO, GRIS, BLANCO = (33, 37, 41), (90, 98, 104), (255, 255, 255)


@dataclass(frozen=True)
class Marca:
    color: tuple[int, int, int]
    logo: Image.Image | None = None


@dataclass(frozen=True)
class Contenido:
    empresa: str
    puesto: str
    area: str
    vacantes: int
    requisitos: list[str] = field(default_factory=list)
    funciones: list[str] = field(default_factory=list)
    borrador: bool = False


def leer_marca(valor: dict) -> Marca:
    color = valor.get('color_primario') or COLOR_BASE
    if not isinstance(color, str) or not re.fullmatch(r'#[0-9a-fA-F]{6}', color):
        raise BusinessRule('El color de la marca no es válido. Usa el formato #RRGGBB.',
                           [{'campo': 'marca.color_primario', 'motivo': 'formato inválido'}])
    logo = _leer_logo(valor['logo_base64']) if valor.get('logo_base64') else None
    return Marca(tuple(int(color[i:i + 2], 16) for i in (1, 3, 5)), logo)


def _leer_logo(dato) -> Image.Image:
    error = BusinessRule('El logo de la marca no es válido. Usa un PNG o JPG en base64 de hasta 1 MB.',
                         [{'campo': 'marca.logo_base64', 'motivo': 'imagen inválida'}])
    if not isinstance(dato, str) or len(dato) > LOGO_MAX_BYTES * 4 // 3 + 100:
        raise error
    try:
        crudo = base64.b64decode(re.sub(r'^data:image/\w+;base64,', '', dato), validate=True)
        imagen = Image.open(io.BytesIO(crudo), formats=('PNG', 'JPEG'))
        if imagen.width * imagen.height > LOGO_MAX_PIXELES:  # se revisa antes de descomprimir
            raise error
        return imagen.convert('RGBA')
    except (binascii.Error, UnidentifiedImageError, OSError, ValueError, SyntaxError) as exc:
        raise error from exc


def _fuente(tamano: int, negrita: bool = False):
    return ImageFont.truetype(str(FUENTES / ('VeraBd.ttf' if negrita else 'Vera.ttf')), tamano)


def _texto_sobre(color) -> tuple[int, int, int]:
    """Blanco u oscuro, el que tenga más contraste con el color de la marca (WCAG)."""
    def lum(c):
        r, g, b = (x / 255 / 12.92 if x / 255 <= 0.03928 else ((x / 255 + 0.055) / 1.055) ** 2.4 for x in c)
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    fondo = lum(color)
    return BLANCO if 1.05 / (fondo + 0.05) >= (fondo + 0.05) / (lum(OSCURO) + 0.05) else OSCURO


def _lineas(texto: str, fuente, ancho: int, maximo: int) -> tuple[list[str], bool]:
    """Divide el texto en líneas que entran en `ancho`. El bool indica si hubo que cortarlo."""
    def corta(t):
        while t and fuente.getlength(t + '…') > ancho:
            t = t[:-1].rstrip()
        return t + '…'
    lineas, actual = [], ''
    for palabra in texto.split():
        prueba = f'{actual} {palabra}'.strip()
        if fuente.getlength(prueba) <= ancho:
            actual = prueba
            continue
        if actual:
            lineas.append(actual)
        actual = palabra
    if actual:
        lineas.append(actual)
    cortado = len(lineas) > maximo
    if cortado:
        lineas = lineas[:maximo - 1] + [' '.join(lineas[maximo - 1:])]
    for i, linea in enumerate(lineas):
        if fuente.getlength(linea) > ancho:
            lineas[i], cortado = corta(linea), True
    return lineas, cortado


def generar_pieza(contenido: Contenido, marca: Marca, formato: str = 'cuadrada') -> bytes:
    ancho, alto = FORMATOS[formato]
    escala = ESCALAS[formato]
    px = lambda n: round(n * escala)  # noqa: E731
    margen = px(72)
    util = ancho - 2 * margen
    imagen = Image.new('RGB', (ancho, alto), BLANCO)
    dibujo = ImageDraw.Draw(imagen)
    sobre = _texto_sobre(marca.color)

    # Cabecera blanca: logo, o nombre de la empresa si no hay logo.
    cabecera = px(300 if formato == 'historia' else 170)
    if marca.logo:
        logo = marca.logo.copy()
        factor = min(util / logo.width, cabecera * 0.62 / logo.height)
        logo = logo.resize((max(1, round(logo.width * factor)), max(1, round(logo.height * factor))), Image.LANCZOS)
        imagen.paste(logo, (margen, (cabecera - logo.height) // 2), logo)
    else:
        fuente = _fuente(px(42), True)
        linea = _lineas(contenido.empresa, fuente, util, 1)[0][0]
        dibujo.text((margen, cabecera / 2), linea, font=fuente, fill=OSCURO, anchor='lm')

    # Franja con el color de la empresa: puesto, área y vacantes. El puesto se achica hasta entrar en 3 líneas.
    for tamano in (84, 72, 60, 50, 42):
        fuente_puesto = _fuente(px(tamano), True)
        lineas, cortado = _lineas(contenido.puesto, fuente_puesto, util, 3)
        if not cortado:
            break
    alto_puesto = round(fuente_puesto.size * 1.2)
    franja = px(48) + px(60) + alto_puesto * len(lineas) + px(66) + px(36)
    dibujo.rectangle((0, cabecera, ancho, cabecera + franja), fill=marca.color)
    y = cabecera + px(48)
    dibujo.text((margen, y), 'Buscamos', font=_fuente(px(38)), fill=sobre)
    y += px(60)
    for linea in lineas:
        dibujo.text((margen, y), linea, font=fuente_puesto, fill=sobre)
        y += alto_puesto
    vacantes = f"{contenido.vacantes} vacante{'s' if contenido.vacantes != 1 else ''}"
    fuente = _fuente(px(32))
    area = _lineas(contenido.area, fuente, util - fuente.getlength(f' · {vacantes}'), 1)[0]
    dibujo.text((margen, y + px(18)), ' · '.join(area + [vacantes]), font=fuente, fill=sobre)

    # Requisitos y, si queda espacio, funciones: solo lo que entra completo antes del pie.
    pie = alto - px(150)
    y = cabecera + franja + px(44)
    fuente = _fuente(px(34))
    alto_linea = round(fuente.size * 1.35)
    for titulo, items in (('Requisitos', contenido.requisitos), ('Lo que harás', contenido.funciones)):
        for i, item in enumerate(items):
            lineas = _lineas(item, fuente, util - px(40), 2)[0]
            if y + alto_linea * len(lineas) + (0 if i else px(58)) > pie - px(12):
                break
            if i == 0:
                dibujo.text((margen, y), titulo, font=_fuente(px(38), True), fill=OSCURO)
                y += px(58)
            radio = px(7)
            centro = y + alto_linea // 2 - px(3)
            dibujo.ellipse((margen, centro - radio, margen + 2 * radio, centro + radio), fill=marca.color)
            for linea in lineas:
                dibujo.text((margen + px(40), y), linea, font=fuente, fill=GRIS)
                y += alto_linea
            y += px(10)
        y += px(26)

    dibujo.rectangle((0, pie, ancho, alto), fill=marca.color)
    llamado = 'BORRADOR: no publicar' if contenido.borrador else 'Postula en el enlace de esta publicación'
    fuente = _fuente(px(38), True)
    if fuente.getlength(llamado) > util:
        fuente = _fuente(int(fuente.size * util / fuente.getlength(llamado)), True)
    dibujo.text((ancho / 2, (pie + alto) / 2), llamado, font=fuente, fill=sobre, anchor='mm')

    salida = io.BytesIO()
    imagen.save(salida, 'PNG', optimize=True)
    return salida.getvalue()
