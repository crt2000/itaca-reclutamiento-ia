"""S8-1: de un archivo de CV a datos comparables. No guarda nada ni decide nada.

`leer_cv` es la entrada para la postulación (S7-2) y el motor de puntaje (S8-2). Orden:
validar el archivo → separar el texto oculto → quitar órdenes y datos sensibles → leer → comprobar contra el CV.
"""
import re
from dataclasses import dataclass, field
from datetime import date

from app.core.db import utcnow
from app.core.ia import IANoDisponible
from app.modules.cv import periodos
from app.modules.cv.extraccion import extraer
from app.modules.cv.lectores import Lector, LectorReglas, obtener_lector
from app.modules.cv.limpieza import normalizar, quitar_instrucciones, quitar_sensibles, sin_invisibles
from app.modules.cv.schemas import CVEstructurado, CVLeido, ExperienciaOut


@dataclass
class Lectura:
    cv_estructurado: CVEstructurado | None
    lector: str
    lector_version: str
    alertas: list[str] = field(default_factory=list)
    datos_omitidos: list[str] = field(default_factory=list)
    # Texto visible y ya limpio, para buscar evidencia en el puntaje (S8-2). No se expone por la API.
    texto: str = ''


def _cita(texto: str) -> str:
    texto = ' '.join(texto.split())
    return f'«{texto[:150]}{"…" if len(texto) > 150 else ""}»'


def _palabras(texto: str) -> list[str]:
    return re.findall(r'\w+', normalizar(texto))


def _con_evidencia(leido: CVLeido, texto: str) -> tuple[CVLeido, int]:
    """Quita lo que no está escrito en el CV: una IA puede inventar, o repetir una orden escondida."""
    fuente = f" {' '.join(_palabras(texto))} "
    quitados = 0

    def esta(valor):
        return not valor or f" {' '.join(_palabras(valor))} " in fuente

    def todas(valor):  # el lector puede unir textos separados en el CV: "Inglés (intermedio)"
        return all(f' {p} ' in fuente for p in _palabras(valor or ''))

    experiencia, formacion = [], []
    for e in leido.experiencia:
        if any((e.cargo, e.empresa, e.periodo, e.descripcion)) and esta(e.cargo) and esta(e.empresa):
            periodo = e.periodo if todas(e.periodo) else None
            descripcion = e.descripcion if todas(e.descripcion) else None
            quitados += (periodo != e.periodo) + (descripcion != e.descripcion)
            experiencia.append(e.model_copy(update={'periodo': periodo, 'descripcion': descripcion}))
        else:
            quitados += 1
    for f in leido.formacion:
        if (f.titulo or f.institucion) and esta(f.titulo) and esta(f.institucion) and todas(f.periodo):
            formacion.append(f)
        else:
            quitados += 1
    conocimientos = [c for c in leido.conocimientos if c and esta(c)]
    idiomas = [i for i in leido.idiomas if i and todas(i)]
    quitados += len(leido.conocimientos) - len(conocimientos) + len(leido.idiomas) - len(idiomas)
    return CVLeido(experiencia=experiencia, formacion=formacion, conocimientos=conocimientos, idiomas=idiomas), quitados


def leer_cv(contenido: bytes, lector: Lector | None = None, hoy: date | None = None) -> Lectura:
    hoy = hoy or utcnow().date()
    bruto = extraer(contenido)
    alertas = []
    if bruto.oculto.strip():
        alertas.append(f'El CV tenía texto oculto ({_cita(sin_invisibles(bruto.oculto))}). No se usó para leer el CV.')
    texto, ordenes = quitar_instrucciones(sin_invisibles(bruto.visible))
    alertas += [f'El CV tenía una frase dirigida a la IA ({_cita(o)}). Se trató como dato y no se usó.' for o in ordenes]
    texto, omitidos = quitar_sensibles(texto)
    texto = '\n'.join(linea.strip() for linea in texto.splitlines() if linea.strip())

    if len(_palabras(texto)) < 10:
        alertas.append('No se encontró texto en el CV. Puede ser un escaneo o una imagen: revísalo a mano.')
        return Lectura(None, 'ninguno', '1', alertas, omitidos, texto)

    try:
        lector = lector or obtener_lector()
        leido = lector.leer(texto)
    except IANoDisponible as exc:
        # La postulación no se detiene si falla la IA; queda registrado qué lector se usó.
        lector = LectorReglas()
        leido = lector.leer(texto)
        alertas.append(f'{exc.mensaje} El CV se leyó con reglas: revisa los datos con el archivo original.')
    leido, quitados = _con_evidencia(leido, texto)
    if quitados:
        alertas.append(f'Se quitaron {quitados} datos que no se encontraron en el texto del CV.')
    sin_cargo = [e.periodo or e.empresa or 'sin fechas' for e in leido.experiencia if not e.cargo]
    if sin_cargo:
        alertas.append(f"No se reconoció el cargo de {len(sin_cargo)} trabajos ({', '.join(sin_cargo[:5])}). Revisa el CV original.")
    if not leido.experiencia and not leido.formacion:
        alertas.append('No se reconocieron experiencia ni formación. Revisa el CV original.')
    cv = CVEstructurado(
        experiencia=[ExperienciaOut(**e.model_dump(), meses=periodos.meses(e.periodo, hoy)) for e in leido.experiencia],
        formacion=leido.formacion, conocimientos=leido.conocimientos, idiomas=leido.idiomas,
        experiencia_meses=periodos.total([e.periodo for e in leido.experiencia], hoy))
    return Lectura(cv, lector.nombre, lector.version, alertas, omitidos, texto)
