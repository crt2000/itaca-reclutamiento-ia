"""S9-2: respuesta de GET /indicadores y cuerpo de PUT /convocatorias/{id}/terna. Contrato: docs/indicadores."""
from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field


class ResumenOut(BaseModel):
    convocatorias: int
    postulantes: int
    con_terna: int
    # Promedios solo de las convocatorias que ya tienen terna. null si ninguna la tiene.
    dias_solicitud_a_terna: float | None
    dias_publicacion_a_terna: float | None


class IndicadorConvocatoriaOut(BaseModel):
    convocatoria_id: UUID
    titulo: str
    estado: str
    postulantes: int
    evaluados: int
    cumplen_minimos: int
    revisados: int
    pasan: int
    en_terna: int
    terna_en: datetime | None
    dias_solicitud_a_terna: float | None
    dias_publicacion_a_terna: float | None


class IndicadorFuenteOut(BaseModel):
    fuente: str
    postulantes: int
    evaluados: int
    cumplen_minimos: int
    # Sobre los evaluados, de 0 a 100. null si no hay evaluados.
    porcentaje_cumplen: float | None
    puntaje_promedio: float | None
    en_terna: int
    # Menos de 5 evaluados: el porcentaje todavía no permite comparar fuentes.
    pocos_datos: bool


class IndicadoresOut(BaseModel):
    resumen: ResumenOut
    convocatorias: list[IndicadorConvocatoriaOut]
    fuentes: list[IndicadorFuenteOut]


class TernaIn(BaseModel):
    model_config = ConfigDict(extra='forbid')
    candidatos: list[UUID] = Field(min_length=1, max_length=20, description='Candidatos que el gerente elige entrevistar')
