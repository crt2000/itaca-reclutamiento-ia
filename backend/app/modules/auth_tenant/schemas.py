from datetime import date, datetime, timezone
from typing import Annotated, Literal
from uuid import UUID
from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator, model_validator, AfterValidator

RoleCode = Literal['superadmin','admin_empresa','gerente_unidad','analista_gdh','postulante']
Name = Annotated[str,StringConstraints(strip_whitespace=True,min_length=1,max_length=150)]
Email = Annotated[str,StringConstraints(strip_whitespace=True,to_lower=True,min_length=3,max_length=254,pattern=r'^[^\s@]+@[^\s@]+\.[^\s@]+$')]
Password = Annotated[str,StringConstraints(min_length=12,max_length=128)]
Key = Annotated[str,StringConstraints(pattern=r'^[a-z][a-z0-9_.-]{0,79}$')]
UTCDateTime = Annotated[datetime, AfterValidator(lambda value: value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc))]
class Input(BaseModel):
    model_config = ConfigDict(extra='forbid')
class Login(Input):
    email: Email
    password: str = Field(min_length=1,max_length=128)
class Refresh(Input):
    refresh_token: str = Field(min_length=1,max_length=4096)
class Activate(Input):
    token: str = Field(min_length=20,max_length=256)
    password: Password
class TenantCreate(Input):
    nombre: Name
    ruc: str = Field(pattern=r'^(10|15|17|20)[0-9]{9}$')
class AdminCreate(Input):
    nombre: Name
    email: Email
class UserCreate(AdminCreate):
    rol: RoleCode
    unidad_id: int | None = Field(default=None,gt=0)
class UserUpdate(Input):
    rol: RoleCode | None = None
    activo: bool | None = None
    unidad_id: int | None = Field(default=None,gt=0)
    @model_validator(mode='after')
    def check(self):
        if not self.model_fields_set or any(getattr(self,k) is None for k in self.model_fields_set if k != 'unidad_id'):
            raise ValueError('Indique los campos válidos a modificar')
        return self
class LicenseIn(Input):
    plan: Literal['basico','profesional','empresarial']
    max_usuarios: int = Field(gt=0,le=100000)
    inicio: date
    fin: date
    @model_validator(mode='after')
    def dates(self):
        if self.fin <= self.inicio:
            raise ValueError('La fecha fin debe ser posterior al inicio')
        return self
class ConfigIn(Input):
    valor: dict
class ConsentIn(Input):
    finalidad: str = Field(min_length=1,max_length=100)
    version: str = Field(min_length=1,max_length=50)
    aceptado: bool
class ValidateIn(Input):
    unidad_id: int = Field(gt=0)
    revision: int = Field(ge=1)
class UserOut(BaseModel):
    model_config=ConfigDict(from_attributes=True)
    id: UUID
    tenant_id: UUID
    nombre: str
    email: str
    rol: RoleCode
    activo: bool
    unidad_id: int | None = None
    ultimo_acceso: UTCDateTime | None
class TenantBrief(BaseModel):
    id: UUID
    nombre: str
class AdminBrief(BaseModel):
    id: UUID
    nombre: str
    email: str
class TenantOut(TenantBrief):
    ruc: str | None
    activa: bool
    administrador: AdminBrief | None
    licencia: LicenseIn | None
    usuarios_activos: int
    created_at: UTCDateTime
class TokenOut(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = 'bearer'
    expires_in: int
    usuario: UserOut
    tenant: TenantBrief
class ConfigOut(BaseModel):
    clave: str
    version: int
    valor: dict
class ConsentOut(ConsentIn):
    model_config=ConfigDict(from_attributes=True)
    id: UUID
    fecha: UTCDateTime
class AuditUser(BaseModel):
    id: UUID
    nombre: str
class AuditOut(BaseModel):
    id: UUID
    fecha: UTCDateTime
    usuario: AuditUser
    accion: str
    entidad: str
    entidad_id: str
    entidad_nombre: str
    campo: str | None
    valor_anterior: str | None
    valor_nuevo: str | None
    unidad_id: int | None
class ValidationOut(BaseModel):
    unidad_id: int
    estado: Literal['borrador','validado']
    validado_por: UUID | None
    validado_en: UTCDateTime | None
    revision: int
