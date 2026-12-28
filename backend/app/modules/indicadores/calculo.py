"""S9-2: cálculo de indicadores y reglas de la terna.

Sin base de datos ni endpoints: las postulaciones (S7-2) y su puntaje (S8-2) todavía no existen en develop.
Cuando existan, el servicio filtra por empresa y unidad, arma `Proceso` y `Postulacion` y llama a `calcular`.
Ningún indicador usa ni muestra datos personales.
"""
from collections.abc import Iterable
from dataclasses import dataclass
from datetime import datetime
from statistics import mean
from uuid import UUID

from app.core.errors import BusinessRule, Conflict
from app.modules.indicadores.schemas import IndicadorConvocatoriaOut, IndicadoresOut, IndicadorFuenteOut, ResumenOut

MIN_EVALUADOS = 5
SIN_FUENTE = 'directo'


@dataclass(frozen=True)
class Proceso:
    convocatoria_id: UUID
    titulo: str
    estado: str
    solicitada_en: datetime | None  # requerimientos.enviado_en
    publicada_en: datetime | None  # convocatorias.publicado_en
    terna_en: datetime | None  # primera vez que el gerente confirmó la terna


@dataclass(frozen=True)
class Postulacion:
    id: UUID
    convocatoria_id: UUID
    fuente: str | None = None
    puntaje: float | None = None  # None: todavía no se evaluó
    cumple_minimos: bool | None = None
    decision: str = 'pendiente'  # pendiente | pasa | no_pasa, siempre de una persona de GDH
    en_terna: bool = False


def _dias(desde: datetime | None, hasta: datetime | None) -> float | None:
    if desde is None or hasta is None or hasta < desde:
        return None
    return round((hasta - desde).total_seconds() / 86400, 1)


def _promedio(valores: Iterable[float | None]) -> float | None:
    validos = [v for v in valores if v is not None]
    return round(mean(validos), 1) if validos else None


def _por_convocatoria(proceso: Proceso, postulaciones: list[Postulacion]) -> IndicadorConvocatoriaOut:
    return IndicadorConvocatoriaOut(
        convocatoria_id=proceso.convocatoria_id, titulo=proceso.titulo, estado=proceso.estado,
        postulantes=len(postulaciones),
        evaluados=sum(p.puntaje is not None for p in postulaciones),
        cumplen_minimos=sum(p.cumple_minimos is True for p in postulaciones),
        revisados=sum(p.decision != 'pendiente' for p in postulaciones),
        pasan=sum(p.decision == 'pasa' for p in postulaciones),
        en_terna=sum(p.en_terna for p in postulaciones),
        terna_en=proceso.terna_en,
        dias_solicitud_a_terna=_dias(proceso.solicitada_en, proceso.terna_en),
        dias_publicacion_a_terna=_dias(proceso.publicada_en, proceso.terna_en))


def _por_fuente(fuente: str, postulaciones: list[Postulacion]) -> IndicadorFuenteOut:
    evaluadas = [p for p in postulaciones if p.puntaje is not None]
    cumplen = sum(p.cumple_minimos is True for p in evaluadas)
    return IndicadorFuenteOut(
        fuente=fuente, postulantes=len(postulaciones), evaluados=len(evaluadas), cumplen_minimos=cumplen,
        porcentaje_cumplen=round(100 * cumplen / len(evaluadas), 1) if evaluadas else None,
        puntaje_promedio=_promedio(p.puntaje for p in evaluadas),
        en_terna=sum(p.en_terna for p in postulaciones),
        pocos_datos=len(evaluadas) < MIN_EVALUADOS)


def calcular(procesos: list[Proceso], postulaciones: list[Postulacion]) -> IndicadoresOut:
    """Solo cuenta las postulaciones de los `procesos` recibidos: un filtro por unidad no deja pasar otras."""
    por_convocatoria: dict[UUID, list[Postulacion]] = {p.convocatoria_id: [] for p in procesos}
    por_fuente: dict[str, list[Postulacion]] = {}
    for p in postulaciones:
        if p.convocatoria_id in por_convocatoria:
            por_convocatoria[p.convocatoria_id].append(p)
            por_fuente.setdefault(p.fuente or SIN_FUENTE, []).append(p)
    convocatorias = [_por_convocatoria(p, por_convocatoria[p.convocatoria_id]) for p in procesos]
    fuentes = [_por_fuente(f, ps) for f, ps in por_fuente.items()]
    # Primero las fuentes con datos suficientes y, entre ellas, las que traen más candidatos que cumplen el perfil.
    fuentes.sort(key=lambda f: (f.pocos_datos, -(f.porcentaje_cumplen or 0), -(f.puntaje_promedio or 0), -f.postulantes, f.fuente))
    return IndicadoresOut(
        resumen=ResumenOut(
            convocatorias=len(convocatorias), postulantes=sum(c.postulantes for c in convocatorias),
            con_terna=sum(c.terna_en is not None for c in convocatorias),
            dias_solicitud_a_terna=_promedio(c.dias_solicitud_a_terna for c in convocatorias),
            dias_publicacion_a_terna=_promedio(c.dias_publicacion_a_terna for c in convocatorias)),
        convocatorias=convocatorias, fuentes=fuentes)


def validar_terna(estado_convocatoria: str, postulaciones: list[Postulacion], elegidos: list[UUID]) -> list[Postulacion]:
    """RN-INF-02 y RN-EVA-03: el gerente elige, y solo entre los candidatos que GDH ya revisó y aprobó.

    `postulaciones` son las de esa convocatoria. No mira el puntaje: la IA ordena, no decide.
    """
    if estado_convocatoria not in ('publicada', 'cerrada'):
        raise Conflict('La convocatoria todavía no se publicó.')
    if not elegidos:
        raise BusinessRule('Elige al menos un candidato.', [{'campo': 'candidatos', 'motivo': 'vacío'}])
    if len(set(elegidos)) != len(elegidos):
        raise BusinessRule('Hay candidatos repetidos.', [{'campo': 'candidatos', 'motivo': 'repetidos'}])
    por_id = {p.id: p for p in postulaciones}
    # Mismo mensaje si no existe, es de otra convocatoria o de otra empresa: no se revela cuál.
    if any(i not in por_id for i in elegidos):
        raise BusinessRule('Algún candidato no pertenece a esta convocatoria.', [{'campo': 'candidatos', 'motivo': 'no encontrado'}])
    if any(por_id[i].decision != 'pasa' for i in elegidos):
        raise BusinessRule('Solo se puede elegir a candidatos que GDH marcó como «pasa».', [{'campo': 'candidatos', 'motivo': 'sin aprobar por GDH'}])
    return [por_id[i] for i in elegidos]
