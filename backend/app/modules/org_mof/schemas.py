from datetime import datetime
from typing import Annotated, Literal

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator

TipoArea = Literal["unidad_negocio", "gerencia", "departamento", "area", "equipo"]
EstadoPuesto = Literal["activo", "inactivo"]
RolProceso = Literal["responsable", "participa"]

Nombre = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=150)]
Codigo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=30)]
ItemLista = Annotated[str, StringConstraints(strip_whitespace=True, max_length=500)]


def _limpiar_lista(v: list[str]) -> list[str]:
    """Quita elementos vacíos y duplicados exactos, conservando el orden."""
    vistos, out = set(), []
    for item in v or []:
        if item and item not in vistos:
            vistos.add(item)
            out.append(item)
    return out


# ---------------------------------------------------------------- Áreas
class AreaCreate(BaseModel):
    nombre: Nombre
    codigo: Codigo | None = None
    tipo: TipoArea = "area"
    descripcion: str | None = Field(default=None, max_length=2000)
    area_padre_id: int | None = None
    activo: bool = True


class AreaUpdate(BaseModel):
    nombre: Nombre | None = None
    codigo: Codigo | None = None
    tipo: TipoArea | None = None
    descripcion: str | None = Field(default=None, max_length=2000)
    area_padre_id: int | None = None
    activo: bool | None = None


class AreaOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    nombre: str
    codigo: str | None
    tipo: TipoArea
    descripcion: str | None
    area_padre_id: int | None
    activo: bool
    created_at: datetime
    updated_at: datetime


# ---------------------------------------------------------------- MOF
class MOFIn(BaseModel):
    mision: str | None = Field(default=None, max_length=2000, description="Objetivo o misión del puesto")
    funciones_principales: list[ItemLista] = Field(default_factory=list, max_length=50)
    responsabilidades: list[ItemLista] = Field(default_factory=list, max_length=50)
    competencias_blandas: list[ItemLista] = Field(default_factory=list, max_length=50)
    requisitos_minimos: list[ItemLista] = Field(default_factory=list, max_length=50)
    requisitos_deseables: list[ItemLista] = Field(default_factory=list, max_length=50)

    @field_validator(
        "funciones_principales",
        "responsabilidades",
        "competencias_blandas",
        "requisitos_minimos",
        "requisitos_deseables",
    )
    @classmethod
    def _limpiar(cls, v: list[str]) -> list[str]:
        return _limpiar_lista(v)

    @model_validator(mode="after")
    def _al_menos_una_funcion(self) -> "MOFIn":
        if not self.funciones_principales:
            raise ValueError("Debe registrar al menos una función principal (funciones_principales)")
        return self


class MOFOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    mision: str | None
    funciones_principales: list[str]
    responsabilidades: list[str]
    competencias_blandas: list[str]
    requisitos_minimos: list[str]
    requisitos_deseables: list[str]
    version: int
    updated_at: datetime


# ---------------------------------------------------------------- Procesos MAPRO
class ProcesoCreate(BaseModel):
    codigo: Codigo
    nombre: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)]
    descripcion: str | None = Field(default=None, max_length=2000)


class ProcesoUpdate(BaseModel):
    codigo: Codigo | None = None
    nombre: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=200)] | None = None
    descripcion: str | None = Field(default=None, max_length=2000)


class ProcesoOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    codigo: str
    nombre: str
    descripcion: str | None
    created_at: datetime
    updated_at: datetime


class ProcesoVinculo(BaseModel):
    proceso_id: int
    rol: RolProceso = "participa"


class ProcesoVinculadoOut(BaseModel):
    proceso_id: int
    codigo: str
    nombre: str
    rol: RolProceso


# ---------------------------------------------------------------- Puestos
class PuestoCreate(BaseModel):
    nombre: Nombre
    codigo: Codigo | None = Field(default=None, description="Si no se envía, se genera (P0001, P0002...)")
    area_id: int
    reporta_a_puesto_id: int | None = None
    estado: EstadoPuesto = "activo"
    mof: MOFIn | None = None
    procesos: list[ProcesoVinculo] = Field(default_factory=list)


class PuestoUpdate(BaseModel):
    """Actualización parcial. Para quitar el jefe enviar `"reporta_a_puesto_id": null`."""

    nombre: Nombre | None = None
    codigo: Codigo | None = None
    area_id: int | None = None
    reporta_a_puesto_id: int | None = None
    estado: EstadoPuesto | None = None
    mof: MOFIn | None = None
    procesos: list[ProcesoVinculo] | None = None


class PuestoResumen(BaseModel):
    id: int
    codigo: str
    nombre: str
    area_id: int
    area_nombre: str
    reporta_a_puesto_id: int | None
    reporta_a_nombre: str | None
    estado: EstadoPuesto
    tiene_mof: bool
    created_at: datetime
    updated_at: datetime


class PuestoDetalle(PuestoResumen):
    mof: MOFOut | None
    procesos: list[ProcesoVinculadoOut]


# ---------------------------------------------------------------- Organigrama (solo lectura)
class NodoPuesto(BaseModel):
    id: int
    codigo: str
    nombre: str
    estado: EstadoPuesto
    reporta_a_puesto_id: int | None


class NodoArea(BaseModel):
    id: int
    nombre: str
    tipo: TipoArea
    area_padre_id: int | None
    puestos: list[NodoPuesto]
    subareas: list["NodoArea"]


# ---------------------------------------------------------------- Importación
class ErrorFila(BaseModel):
    fila: int = Field(description="Número de fila en el archivo (la fila 1 es la cabecera)")
    columna: str
    motivo: str


class FilaVistaPrevia(BaseModel):
    fila: int
    accion: Literal["crear", "actualizar"] | None
    valido: bool
    datos: dict


class LoteOut(BaseModel):
    id: str
    archivo_nombre: str
    formato: str
    estado: Literal["vista_previa", "confirmado", "rechazado"]
    resumen: dict
    errores: list[ErrorFila]
    filas: list[FilaVistaPrevia]
    created_at: datetime
    confirmado_at: datetime | None
