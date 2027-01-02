"""Identidad, permisos globales y datos segregados por empresa."""
import uuid
from datetime import date, datetime
from sqlalchemy import (Boolean, CheckConstraint, Date, DateTime, ForeignKey,
                        ForeignKeyConstraint, Integer, JSON, String, Text, UniqueConstraint, Uuid)
from sqlalchemy.orm import Mapped, mapped_column
from app.core.db import Base, TimestampMixin, utcnow

class Tenant(TimestampMixin, Base):
    __tablename__ = 'tenants'
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    nombre: Mapped[str] = mapped_column(String(150))
    ruc: Mapped[str | None] = mapped_column(String(11), unique=True)
    activa: Mapped[bool] = mapped_column(Boolean, default=True)
    interna: Mapped[bool] = mapped_column(Boolean, default=False)

class Role(Base):
    __tablename__ = 'roles'
    codigo: Mapped[str] = mapped_column(String(30), primary_key=True)

class Permission(Base):
    __tablename__ = 'permissions'
    codigo: Mapped[str] = mapped_column(String(60), primary_key=True)

class RolePermission(Base):
    __tablename__ = 'role_permissions'
    rol: Mapped[str] = mapped_column(ForeignKey('roles.codigo'), primary_key=True)
    permiso: Mapped[str] = mapped_column(ForeignKey('permissions.codigo'), primary_key=True)

class User(TimestampMixin, Base):
    __tablename__ = 'users'
    __table_args__ = (
        UniqueConstraint('tenant_id','id',name='uq_users_tenant_id'),
        CheckConstraint('email = lower(email)',name='ck_users_email_normalizado'),
        ForeignKeyConstraint(['tenant_id','unidad_id'],['org_areas.tenant_id','org_areas.id'],name='fk_users_unidad'),
    )
    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'), index=True)
    nombre: Mapped[str] = mapped_column(String(150))
    email: Mapped[str] = mapped_column(String(254), unique=True)
    password_hash: Mapped[str | None] = mapped_column(String(255))
    rol: Mapped[str] = mapped_column(ForeignKey('roles.codigo'))
    activo: Mapped[bool] = mapped_column(Boolean, default=True)
    unidad_id: Mapped[int | None] = mapped_column(Integer)
    ultimo_acceso: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

class License(TimestampMixin, Base):
    __tablename__ = 'licencias'
    __table_args__ = (CheckConstraint('max_usuarios > 0',name='ck_licencia_max'), CheckConstraint('fin > inicio',name='ck_licencia_fechas'))
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),primary_key=True)
    plan: Mapped[str] = mapped_column(String(20))
    max_usuarios: Mapped[int] = mapped_column(Integer)
    inicio: Mapped[date] = mapped_column(Date)
    fin: Mapped[date] = mapped_column(Date)

class AuthSession(Base):
    __tablename__ = 'auth_sessions'
    __table_args__ = (ForeignKeyConstraint(['tenant_id','user_id'],['users.tenant_id','users.id'],name='fk_session_user'),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid,primary_key=True,default=uuid.uuid4)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid,index=True)
    refresh_hash: Mapped[str] = mapped_column(String(64))
    generation: Mapped[int] = mapped_column(Integer,default=1)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    revoked_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True),default=utcnow)

class Invitation(Base):
    __tablename__ = 'auth_invitaciones'
    __table_args__ = (ForeignKeyConstraint(['tenant_id','user_id'],['users.tenant_id','users.id'],name='fk_inv_user'),)
    token_hash: Mapped[str] = mapped_column(String(64),primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    expires_at: Mapped[datetime] = mapped_column(DateTime(timezone=True))
    used_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))

class BaseConfig(TimestampMixin, Base):
    __tablename__ = 'configuracion_base'
    clave: Mapped[str] = mapped_column(String(80),primary_key=True)
    valor: Mapped[dict] = mapped_column(JSON)
    version: Mapped[int] = mapped_column(Integer,default=1)

class TenantConfig(TimestampMixin, Base):
    __tablename__ = 'configuracion_tenant'
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),primary_key=True)
    clave: Mapped[str] = mapped_column(ForeignKey('configuracion_base.clave'),primary_key=True)
    valor: Mapped[dict] = mapped_column(JSON)

class PositionConfig(TimestampMixin, Base):
    __tablename__ = 'configuracion_puesto'
    __table_args__ = (ForeignKeyConstraint(['tenant_id','puesto_id'],['org_puestos.tenant_id','org_puestos.id'],name='fk_config_puesto',ondelete='CASCADE'),)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),primary_key=True)
    puesto_id: Mapped[int] = mapped_column(Integer,primary_key=True)
    clave: Mapped[str] = mapped_column(ForeignKey('configuracion_base.clave'),primary_key=True)
    valor: Mapped[dict] = mapped_column(JSON)

class Consent(Base):
    __tablename__ = 'consentimientos'
    __table_args__ = (ForeignKeyConstraint(['tenant_id','user_id'],['users.tenant_id','users.id'],name='fk_consent_user'),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid,primary_key=True,default=uuid.uuid4)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    finalidad: Mapped[str] = mapped_column(String(100))
    version: Mapped[str] = mapped_column(String(50))
    aceptado: Mapped[bool] = mapped_column(Boolean)
    fecha: Mapped[datetime] = mapped_column(DateTime(timezone=True),default=utcnow)

class Audit(Base):
    __tablename__ = 'org_auditoria'
    __table_args__ = (ForeignKeyConstraint(['tenant_id','user_id'],['users.tenant_id','users.id'],name='fk_audit_user'),)
    id: Mapped[uuid.UUID] = mapped_column(Uuid,primary_key=True,default=uuid.uuid4)
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),index=True)
    user_id: Mapped[uuid.UUID] = mapped_column(Uuid)
    usuario_nombre: Mapped[str] = mapped_column(String(150))
    fecha: Mapped[datetime] = mapped_column(DateTime(timezone=True),default=utcnow,index=True)
    accion: Mapped[str] = mapped_column(String(20))
    entidad: Mapped[str] = mapped_column(String(20))
    entidad_id: Mapped[str] = mapped_column(String(64))
    entidad_nombre: Mapped[str] = mapped_column(String(255))
    unidad_id: Mapped[int | None] = mapped_column(Integer,index=True)
    campo: Mapped[str | None] = mapped_column(String(80))
    valor_anterior: Mapped[str | None] = mapped_column(Text)
    valor_nuevo: Mapped[str | None] = mapped_column(Text)

class OrgValidation(Base):
    __tablename__ = 'org_validaciones'
    __table_args__ = (
        ForeignKeyConstraint(['tenant_id','unidad_id'],['org_areas.tenant_id','org_areas.id'],name='fk_validacion_unidad',ondelete='CASCADE'),
        ForeignKeyConstraint(['tenant_id','validado_por'],['users.tenant_id','users.id'],name='fk_validacion_user'),
        CheckConstraint("estado IN ('borrador','validado')",name='ck_org_validacion_estado'),
    )
    tenant_id: Mapped[uuid.UUID] = mapped_column(ForeignKey('tenants.id'),primary_key=True)
    unidad_id: Mapped[int] = mapped_column(Integer,primary_key=True)
    estado: Mapped[str] = mapped_column(String(20),default='borrador')
    validado_por: Mapped[uuid.UUID | None] = mapped_column(Uuid)
    validado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    revision: Mapped[int] = mapped_column(Integer,default=1)
