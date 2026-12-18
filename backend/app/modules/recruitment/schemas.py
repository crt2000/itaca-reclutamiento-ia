from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, Field, StringConstraints, model_validator
from app.modules.auth_tenant.schemas import Input, UTCDateTime

Estado = Literal['borrador', 'enviada', 'aprobada', 'observada', 'cancelada']
Motivo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=10, max_length=1000)]
Comentario = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]
Cantidad = Annotated[int, Field(strict=True, ge=1, le=50)]
Version = Annotated[int, Field(strict=True, ge=1)]


class Crear(Input):
    puesto_id: Annotated[int, Field(strict=True, gt=0)]
    motivo: Motivo
    cantidad: Cantidad
    fecha_requerida: date
    perfil_version: Version | None = None


class Editar(Input):
    motivo: Motivo | None = None
    cantidad: Cantidad | None = None
    fecha_requerida: date | None = None
    perfil_version: Version | None = None

    @model_validator(mode='after')
    def no_vacio(self):
        if not self.model_fields_set or any(getattr(self, k) is None for k in self.model_fields_set):
            raise ValueError('Indica al menos un campo válido, sin valores nulos.')
        return self


class Observar(Input):
    comentario_gdh: Comentario


class Aprobar(Input):
    comentario_gdh: Comentario | None = None


class RequerimientoOut(BaseModel):
    id: UUID
    tenant_id: UUID
    puesto_id: int
    unidad_id: int
    solicitante_id: UUID
    solicitante_nombre: str
    puesto_nombre: str
    area_nombre: str
    motivo: str
    cantidad: int
    fecha_requerida: date
    estado: Estado
    perfil_version: int
    perfil_snapshot: dict
    perfil_actual_version: int | None
    perfil_desactualizado: bool
    comentario_gdh: str | None
    revisado_por: UUID | None
    revisado_en: UTCDateTime | None
    enviado_en: UTCDateTime | None
    created_at: UTCDateTime
    updated_at: UTCDateTime
