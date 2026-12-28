"""S8-1: CV estructurado. Mismos campos que `cv_estructurado` en docs/candidatos (S8-4)."""
from pydantic import BaseModel


class Experiencia(BaseModel):
    cargo: str
    empresa: str
    periodo: str | None
    descripcion: str | None


class Formacion(BaseModel):
    titulo: str
    institucion: str
    periodo: str | None


class CVLeido(BaseModel):
    """Lo que produce un lector, sea por reglas o por IA."""
    experiencia: list[Experiencia]
    formacion: list[Formacion]
    conocimientos: list[str]
    idiomas: list[str]


class ExperienciaOut(Experiencia):
    # Calculado por el sistema a partir de `periodo`, nunca por la IA. None si no se entiende el periodo.
    meses: int | None


class CVEstructurado(BaseModel):
    experiencia: list[ExperienciaOut]
    formacion: list[Formacion]
    conocimientos: list[str]
    idiomas: list[str]
    # Suma sin contar dos veces los periodos que se cruzan.
    experiencia_meses: int


class LecturaOut(BaseModel):
    # null si el archivo no tiene texto legible (por ejemplo, un escaneo).
    cv_estructurado: CVEstructurado | None
    alertas: list[str]
    # Tipos de dato que se quitaron antes de leer (RN-EVA-06). Nunca el valor.
    datos_omitidos: list[str]
    lector: str
    lector_version: str
