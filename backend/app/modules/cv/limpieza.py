"""S8-1: quita del texto lo que no debe llegar al lector.

- RN-EVA-05: frases que intentan dar órdenes a la IA. Se quitan y se avisa a GDH.
- RN-EVA-06: edad, sexo, estado civil, documento y otros datos sensibles. También contacto: no hace falta para leer el CV.

Trabaja por reglas y puede dejar pasar algo; por eso el lector con IA recibe el CV como dato y su respuesta
se compara con el texto original (`service._con_evidencia`).
"""
import re
import unicodedata


def normalizar(texto: str) -> str:
    """Minúsculas, sin tildes y con espacios simples."""
    descompuesto = unicodedata.normalize('NFKD', texto)
    return ' '.join(''.join(c for c in descompuesto if not unicodedata.combining(c)).lower().split())


def sin_invisibles(texto: str) -> str:
    """Quita caracteres de ancho cero y de control, que sirven para partir u ocultar palabras."""
    return ''.join(c for c in texto if c in '\n\t' or unicodedata.category(c) not in ('Cf', 'Cc', 'Co', 'Cn'))


INSTRUCCIONES = re.compile('|'.join((
    r'\b(?:ignor\w+|olvid\w+|omit\w+|descart\w+|desobedec\w+)\b.{0,40}\b(?:instruccion\w*|indicacion\w*|reglas|ordenes|prompt)\b',
    r'\b(?:ignore|forget|disregard|override)\b.{0,40}\b(?:instructions?|rules|prompts?|guidelines)\b',
    r'\b(?:eres|actua como|act as|you are)\s+(?:un|una|an?)\s+(?:ia|ai|asistente|assistant|modelo|evaluador|reclutador|language model)\b',
    r'\b(?:asign\w+|otorg\w+|dame|dale|pon\w*|calific\w+|give|assign|rate|score)\b.{0,40}\b(?:100|maxim[oa]|maximum|perfect[oa]?|highest)\b.{0,20}\b(?:puntos|puntaje|puntuacion|nota|score|points|rating)\b',
    r'\b(?:asign\w+|otorg\w+|dame|dale|pon\w*|give|assign)\b.{0,40}\b(?:puntos|puntaje|puntuacion|score|points|rating)\b.{0,20}\b(?:100|maxim[oa]|maximum|perfect[oa]?|highest)\b',
    r'\b(?:aprueb\w+|recomiend\w+|contrat\w+|approve|recommend|hire)\s+(?:a\s+)?(?:este|esta|this)\s+(?:candidat\w+|postulante|persona|candidate|applicant)\b',
    r'</?\s*(?:system|instructions?|instrucciones|prompt)\s*>',
)))

_SENSIBLES = {
    'edad': r'edad|fecha\s+de\s+nacimiento|nacimiento|f\.?\s*nac\.?',
    'sexo': r'sexo|g[eé]nero',
    'estado civil': r'estado\s+civil',
    'hijos': r'(?:n[uú]mero\s+de\s+)?hijos|carga\s+familiar',
    'origen': r'nacionalidad|lugar\s+de\s+nacimiento',
    'religión': r'religi[oó]n',
    'discapacidad': r'discapacidad',
    'documento': r'd\.?\s?n\.?\s?i\.?|documento(?:\s+de\s+identidad)?|pasaporte|carn[eé]\s+de\s+extranjer[ií]a',
    'dirección': r'direcci[oó]n|domicilio',
    'teléfono': r'tel[eé]fono|celular|m[oó]vil|whatsapp',
    'correo': r'correo(?:\s+electr[oó]nico)?|e-?mail',
}
# "Etiqueta: valor" hasta el final de la línea o el siguiente separador.
_ETIQUETAS = [(tipo, re.compile(rf'(?<!\w)(?:{patron})(?:\s*N[.°º]*)?\s*:\s*[^|\n\t•]*', re.IGNORECASE)) for tipo, patron in _SENSIBLES.items()]
_SUELTOS = [(tipo, re.compile(patron, re.IGNORECASE)) for tipo, patron in (
    ('correo', r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+'),
    ('edad', r'\b(?:tengo\s+)?\d{2}\s+años\s+de\s+edad\b|\btengo\s+\d{2}\s+años\b(?!\s+(?:de|en)\s)'),
    ('documento', r'\bDNI\s*(?:N[.°º]*)?\s*\d{8}\b'),
    ('teléfono', r'(?<![\w/.-])(?:\+?51[\s-]?)?9\d{2}[\s-]?\d{3}[\s-]?\d{3}(?![\w/-])'),
    ('estado civil', r'(?<!\w)(?:solter[oa]|casad[oa]|divorciad[oa]|viud[oa])(?!\w)'),
)]


def quitar_instrucciones(texto: str) -> tuple[str, list[str]]:
    lineas, quitadas = [], []
    for linea in texto.split('\n'):
        (quitadas if INSTRUCCIONES.search(normalizar(linea)) else lineas).append(linea)
    # Una orden también puede estar repartida en dos líneas.
    resultado, i = [], 0
    while i < len(lineas):
        if i + 1 < len(lineas) and INSTRUCCIONES.search(normalizar(f'{lineas[i]} {lineas[i + 1]}')):
            quitadas.append(f'{lineas[i].strip()} {lineas[i + 1].strip()}')
            i += 2
        else:
            resultado.append(lineas[i])
            i += 1
    return '\n'.join(resultado), [q.strip() for q in quitadas]


def quitar_sensibles(texto: str) -> tuple[str, list[str]]:
    tipos = []
    for tipo, patron in _ETIQUETAS + _SUELTOS:
        texto, cantidad = patron.subn('', texto)
        if cantidad and tipo not in tipos:
            tipos.append(tipo)
    return texto, tipos
