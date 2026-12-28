"""S8-1: meses de experiencia calculados a partir del texto del periodo ("Mar 2022 – Dic 2025", "2019 - actualidad")."""
import re
from datetime import date

# Nombres completos o abreviados: "Marketing 2020" no es marzo de 2020.
_NOMBRES = (r'ene(?:ro)?|jan(?:uary)?|feb(?:rero|ruary)?|mar(?:zo|ch)?|abr(?:il)?|apr(?:il)?|may(?:o)?|jun(?:io|e)?|jul(?:io|y)?'
            r'|ago(?:sto)?|aug(?:ust)?|sep(?:t|tiembre|tember)?|set(?:iembre)?|oct(?:ubre|ober)?|nov(?:iembre|ember)?|dic(?:iembre)?|dec(?:ember)?')
_MES = r'(?:\b(?P<{0}m>' + _NOMBRES + r')\b\.?\s*(?:del?\s+)?|(?<!\d)(?:\d{{1,2}}[/.-])?(?P<{0}n>0?[1-9]|1[0-2])\s*[/.-]\s*)?'
_ANO = r'(?P<{0}a>(?:19|20)\d{{2}})'
_ACTUAL = r'(?P<actual>(?:la\s+)?(?:actualidad|actualmente|actual|presente|fecha|hoy|present|current|now))'
RANGO = re.compile((r'(?:desde\s+)?' + _MES + _ANO).format('i') + r'\s*(?:(?:-|–|—)\s*(?:(?:a|al|hasta)\s+)?|\b(?:a|al|hasta|to)\s+)(?:la\s+)?(?:'
                   + (_MES + _ANO).format('f') + '|' + _ACTUAL + r')\b', re.IGNORECASE)
ANO = re.compile(r'\b(?:19|20)\d{2}\b')
_NUMERO = {'ene': 1, 'jan': 1, 'feb': 2, 'mar': 3, 'abr': 4, 'apr': 4, 'may': 5, 'jun': 6, 'jul': 7, 'ago': 8, 'aug': 8,
           'set': 9, 'sep': 9, 'oct': 10, 'nov': 11, 'dic': 12, 'dec': 12}


def _absoluto(m, lado):
    mes = m[lado + 'm']
    mes = _NUMERO[mes[:3].lower()] if mes else int(m[lado + 'n'] or 1)
    return int(m[lado + 'a']) * 12 + mes - 1


def rango(periodo: str | None, hoy: date) -> tuple[int, int] | None:
    """(mes inicial, mes final) contados desde el año 0. None si no se entiende o es imposible."""
    m = RANGO.search(periodo or '')
    if not m:
        return None
    actual = hoy.year * 12 + hoy.month - 1
    inicio, fin = _absoluto(m, 'i'), actual if m['actual'] else _absoluto(m, 'f')
    return (inicio, fin) if inicio <= fin <= actual + 11 else None


def meses(periodo: str | None, hoy: date) -> int | None:
    r = rango(periodo, hoy)
    return r[1] - r[0] if r else None


def total(periodos: list[str | None], hoy: date) -> int:
    suma, hasta = 0, 0
    for inicio, fin in sorted(r for r in (rango(p, hoy) for p in periodos) if r):
        suma += max(0, fin - max(inicio, hasta))
        hasta = max(hasta, fin)
    return suma
