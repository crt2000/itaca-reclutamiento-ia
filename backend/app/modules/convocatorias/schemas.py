from datetime import date
from typing import Annotated, Literal
from uuid import UUID

from pydantic import BaseModel, StringConstraints, model_validator

from app.modules.auth_tenant.schemas import Input, UTCDateTime
from app.modules.convocatorias.generador import MAX_BOLSA, MAX_REDES

Estado = Literal['borrador', 'en_revision', 'publicada', 'cerrada']
FormatoPieza = Literal['cuadrada', 'historia', 'horizontal']
Titulo = Annotated[str, StringConstraints(strip_whitespace=True, min_length=5, max_length=200)]
TextoRedes = Annotated[str, StringConstraints(strip_whitespace=True, min_length=20, max_length=MAX_REDES)]
TextoBolsa = Annotated[str, StringConstraints(strip_whitespace=True, min_length=50, max_length=MAX_BOLSA)]
Comentario = Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=1000)]


class Crear(Input):
    requerimiento_id: UUID


class Editar(Input):
    titulo: Titulo | None = None
    texto_redes: TextoRedes | None = None
    texto_bolsa: TextoBolsa | None = None

    @model_validator(mode='after')
    def no_vacio(self):
        if not self.model_fields_set or any(getattr(self, k) is None for k in self.model_fields_set):
            raise ValueError('Indica al menos un campo válido, sin valores nulos.')
        return self


class Devolver(Input):
    comentario_revision: Comentario


class Publicar(Input):
    # Obligatorio en true si el perfil MOF cambió después de aprobar el requerimiento.
    perfil_revisado: bool = False


class AlertaTexto(BaseModel):
    campo: str
    criterio: str
    fragmento: str


class EnlaceOut(BaseModel):
    fuente: str
    nombre: str
    url: str


class EnlacesOut(BaseModel):
    convocatoria_id: UUID
    enlaces: list[EnlaceOut]


class ConvocatoriaOut(BaseModel):
    id: UUID
    tenant_id: UUID
    requerimiento_id: UUID
    unidad_id: int
    puesto_id: int
    puesto_nombre: str
    estado: Estado
    titulo: str
    texto_redes: str
    texto_bolsa: str
    cantidad: int
    fecha_requerida: date
    perfil_version: int
    perfil_actual_version: int | None
    perfil_desactualizado: bool
    generador: str
    generador_version: str
    editado: bool
    comentario_revision: str | None
    creado_por: UUID
    publicado_por: UUID | None
    publicado_en: UTCDateTime | None
    cerrado_por: UUID | None
    cerrado_en: UTCDateTime | None
    # RN-CON-02: si no está vacía, no se puede publicar hasta corregir el texto.
    alertas_texto: list[AlertaTexto]
    created_at: UTCDateTime
    updated_at: UTCDateTime
