"""S7-1 / RN-CON-02: detecta requisitos discriminatorios antes de publicar.

Busca frases que se usan como requisito (edad, sexo, estado civil, foto, apariencia...), no palabras sueltas:
"3 años de experiencia" o "atención a la tercera edad" son válidos. Es una ayuda por reglas y no reemplaza
la revisión de GDH: puede haber frases discriminatorias que no reconozca.
"""
import re
import unicodedata

_ANOS = r'\d{2}\s*anos\b(?!\s+(?:de|en)\s+(?:experiencia|trabajo|trayectoria|labor|el|la|puestos?|cargos?))'
_PATRONES = [(criterio, re.compile(patron)) for criterio, patron in (
    ('edad', r'\bedad\s*(?::|maxima|minima|entre|hasta|desde|requerida|no mayor|de\s+\d)'),
    ('edad', r'\b(?:rango|limite)\s+de\s+edad\b'),
    ('edad', r'\b(?:de|entre)\s+(?:los\s+)?\d{2}\s*(?:a|y|-|hasta)\s*(?:los\s+)?' + _ANOS),
    ('edad', r'\b(?:hasta|(?:no\s+)?mayor(?:es)?\s+(?:de|a)|menor(?:es)?\s+(?:de|a))\s+(?:los\s+)?' + _ANOS),
    ('sexo', r'\b(?:sexo|genero)\s*:?\s*(?:masculino|femenino|hombre|mujer|varon)'),
    ('sexo', r'\b(?:solo|solamente|unicamente|exclusivamente|preferentemente|preferiblemente|de preferencia)\s+(?:para\s+)?'
             r'(?:varon(?:es)?|hombres?|mujer(?:es)?|damas?|caballeros?|senoritas?)\b'),
    ('sexo', r'\bsenoritas?\b'),
    ('estado civil', r'\bestado civil\b|\bsolter[oa]s?\b|\bcasad[oa]s?\b'),
    ('situación familiar', r'\bsin\s+(?:hijos|cargas?\s+familiar(?:es)?)\b|\bno\s+(?:estar\s+)?embarazada\b'),
    ('foto', r'\b(?:cv|curriculum|curriculo|hoja de vida)\b[^.\n]{0,30}\bcon\s+foto(?:grafia)?\b'),
    ('foto', r'\bfoto(?:grafia)?\s+(?:reciente|actual(?:izada)?|carnet|tamano)\b'),
    ('foto', r'\b(?:adjuntar|enviar|incluir)\s+(?:una\s+|tu\s+|su\s+)?foto(?:grafia)?\b'),
    ('apariencia', r'\b(?:buena|excelente)\s+(?:presencia|apariencia)\b'),
    ('origen', r'\bnacionalidad\s*:?\s*\w+'),
    ('religión', r'\breligion\s*:?\s*(?:catolic|cristian|evangelic|\w+\s+obligatoria)'),
    ('discapacidad', r'\bsin\s+(?:ninguna\s+)?discapacidad(?:es)?\b'),
)]
# No son requisitos: mayoría de edad legal y frases de inclusión ("sin distinción de sexo, edad...").
_LEGAL = re.compile(r'\b(?:ser\s+)?mayor(?:es)?\s+de\s+(?:edad\b|18\s*anos\b)')
_INCLUSION = re.compile(r'\b(?:sin\s+(?:distincion|discriminacion|importar)|no\s+(?:se\s+)?discrimin\w+|independientemente)\b[^.;\n]*')


def _normalizar(texto: str) -> str:
    sin_tildes = ''.join(c for c in unicodedata.normalize('NFKD', texto) if not unicodedata.combining(c))
    return ' '.join(sin_tildes.lower().split())


def criterios(texto: str) -> list[str]:
    """Criterios discriminatorios encontrados en una frase, sin repetir."""
    limpio = _LEGAL.sub(' ', _INCLUSION.sub(' ', _normalizar(texto)))
    return list(dict.fromkeys(criterio for criterio, patron in _PATRONES if patron.search(limpio)))


def revisar(textos: dict[str, str]) -> list[dict]:
    """Una alerta por línea y criterio: {'campo', 'criterio', 'fragmento'}."""
    alertas = []
    for campo, texto in textos.items():
        for linea in (texto or '').splitlines():
            alertas += [{'campo': campo, 'criterio': c, 'fragmento': linea.strip()[:200]} for c in criterios(linea)]
    return alertas
