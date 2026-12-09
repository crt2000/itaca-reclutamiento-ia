"""Modelo de datos del módulo org_mof (áreas, puestos, ficha MOF, procesos MAPRO).

Aislamiento multiempresa:
- Toda tabla lleva `tenant_id`.
- Las relaciones usan claves foráneas COMPUESTAS (tenant_id, id): la base de datos
  impide que un registro de la empresa A apunte a uno de la empresa B, aunque el
  código tuviera un error (propuesta v4.1, sección 12 "Reglas de integridad").
"""
import uuid
from datetime import datetime

from sqlalchemy import (
    JSON,
    Boolean,
    DateTime,
    ForeignKey,
    ForeignKeyConstraint,
    Integer,
    String,
    Text,
    UniqueConstraint,
    Uuid,
)
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, TimestampMixin, utcnow

TIPOS_AREA = ("unidad_negocio", "gerencia", "departamento", "area", "equipo")
ESTADOS_PUESTO = ("activo", "inactivo")
ROLES_PROCESO = ("responsable", "participa")


class Area(TimestampMixin, Base):
    """Unidad organizativa: unidad de negocio, gerencia, departamento, área o equipo."""

    __tablename__ = "org_areas"
    __table_args__ = (
        UniqueConstraint("tenant_id", "id", name="uq_org_areas_tenant_id_id"),
        UniqueConstraint("tenant_id", "codigo", name="uq_org_areas_tenant_codigo"),
        ForeignKeyConstraint(
            ["tenant_id", "area_padre_id"],
            ["org_areas.tenant_id", "org_areas.id"],
            name="fk_org_areas_padre",
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    nombre: Mapped[str] = mapped_column(String(150), nullable=False)
    codigo: Mapped[str | None] = mapped_column(String(30))
    tipo: Mapped[str] = mapped_column(String(30), nullable=False, default="area")
    descripcion: Mapped[str | None] = mapped_column(Text)
    area_padre_id: Mapped[int | None] = mapped_column(Integer, index=True)
    activo: Mapped[bool] = mapped_column(Boolean, nullable=False, default=True)


class Puesto(TimestampMixin, Base):
    """Definición funcional de un rol (no es la plaza ni la persona)."""

    __tablename__ = "org_puestos"
    __table_args__ = (
        UniqueConstraint("tenant_id", "id", name="uq_org_puestos_tenant_id_id"),
        UniqueConstraint("tenant_id", "codigo", name="uq_org_puestos_tenant_codigo"),
        ForeignKeyConstraint(
            ["tenant_id", "area_id"], ["org_areas.tenant_id", "org_areas.id"], name="fk_org_puestos_area"
        ),
        ForeignKeyConstraint(
            ["tenant_id", "reporta_a_puesto_id"],
            ["org_puestos.tenant_id", "org_puestos.id"],
            name="fk_org_puestos_reporta_a",
        ),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    codigo: Mapped[str] = mapped_column(String(30), nullable=False)
    nombre: Mapped[str] = mapped_column(String(150), nullable=False)
    area_id: Mapped[int] = mapped_column(Integer, index=True, nullable=False)
    reporta_a_puesto_id: Mapped[int | None] = mapped_column(Integer, index=True)
    estado: Mapped[str] = mapped_column(String(20), nullable=False, default="activo")


class PuestoMOF(Base):
    """Ficha MOF vigente del puesto (1 a 1). `version` sube en cada edición."""

    __tablename__ = "org_puesto_mof"
    __table_args__ = (
        ForeignKeyConstraint(
            ["tenant_id", "puesto_id"],
            ["org_puestos.tenant_id", "org_puestos.id"],
            name="fk_org_puesto_mof_puesto",
            ondelete="CASCADE",
        ),
    )

    puesto_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    mision: Mapped[str | None] = mapped_column(Text)
    funciones_principales: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    responsabilidades: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    competencias_blandas: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    requisitos_minimos: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    requisitos_deseables: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    version: Mapped[int] = mapped_column(Integer, nullable=False, default=1)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=utcnow, onupdate=utcnow, nullable=False
    )


class ProcesoMapro(TimestampMixin, Base):
    """Proceso del Manual de Procesos (MAPRO)."""

    __tablename__ = "org_procesos_mapro"
    __table_args__ = (
        UniqueConstraint("tenant_id", "id", name="uq_org_procesos_tenant_id_id"),
        UniqueConstraint("tenant_id", "codigo", name="uq_org_procesos_tenant_codigo"),
    )

    id: Mapped[int] = mapped_column(Integer, primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    codigo: Mapped[str] = mapped_column(String(30), nullable=False)
    nombre: Mapped[str] = mapped_column(String(200), nullable=False)
    descripcion: Mapped[str | None] = mapped_column(Text)


class PuestoProceso(Base):
    """Vinculación puesto ↔ proceso MAPRO."""

    __tablename__ = "org_puesto_procesos"
    __table_args__ = (
        ForeignKeyConstraint(
            ["tenant_id", "puesto_id"],
            ["org_puestos.tenant_id", "org_puestos.id"],
            name="fk_org_puesto_procesos_puesto",
            ondelete="CASCADE",
        ),
        ForeignKeyConstraint(
            ["tenant_id", "proceso_id"],
            ["org_procesos_mapro.tenant_id", "org_procesos_mapro.id"],
            name="fk_org_puesto_procesos_proceso",
            ondelete="CASCADE",
        ),
    )

    puesto_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    proceso_id: Mapped[int] = mapped_column(Integer, primary_key=True)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    rol: Mapped[str] = mapped_column(String(20), nullable=False, default="participa")


class LoteImportacion(Base):
    """Carga masiva Excel/CSV: se guarda en vista previa y se aplica al confirmar."""

    __tablename__ = "org_import_lotes"

    id: Mapped[uuid.UUID] = mapped_column(Uuid, primary_key=True, default=uuid.uuid4)
    tenant_id: Mapped[uuid.UUID] = mapped_column(Uuid, ForeignKey("tenants.id", name="fk_" + __tablename__ + "_tenant"), index=True, nullable=False)
    archivo_nombre: Mapped[str] = mapped_column(String(255), nullable=False)
    formato: Mapped[str] = mapped_column(String(10), nullable=False)
    # vista_previa | confirmado | rechazado
    estado: Mapped[str] = mapped_column(String(20), nullable=False, default="vista_previa")
    filas: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    errores: Mapped[list] = mapped_column(JSON, nullable=False, default=list)
    resumen: Mapped[dict] = mapped_column(JSON, nullable=False, default=dict)
    creado_por: Mapped[str | None] = mapped_column(String(64))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=utcnow, nullable=False)
    confirmado_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
