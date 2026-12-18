"""S6-N1: requerimientos de personal, historial y perfil reproducible."""
from datetime import date, datetime
from uuid import UUID, uuid4

from sqlalchemy import CheckConstraint, Date, DateTime, ForeignKey, ForeignKeyConstraint, Index, Integer, JSON, String, Text, UniqueConstraint, Uuid
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, TimestampMixin


class Requerimiento(TimestampMixin, Base):
    __tablename__ = 'requerimientos'
    __table_args__ = (
        UniqueConstraint('tenant_id', 'id', name='uq_requerimientos_tenant_id'),
        ForeignKeyConstraint(['tenant_id', 'puesto_id'], ['org_puestos.tenant_id', 'org_puestos.id'], name='fk_req_puesto'),
        ForeignKeyConstraint(['tenant_id', 'unidad_id'], ['org_areas.tenant_id', 'org_areas.id'], name='fk_req_unidad'),
        ForeignKeyConstraint(['tenant_id', 'solicitante_id'], ['users.tenant_id', 'users.id'], name='fk_req_solicitante'),
        ForeignKeyConstraint(['tenant_id', 'revisado_por'], ['users.tenant_id', 'users.id'], name='fk_req_revisor'),
        CheckConstraint("estado IN ('borrador','enviada','aprobada','observada','cancelada')", name='ck_req_estado'),
        CheckConstraint('cantidad BETWEEN 1 AND 50', name='ck_req_cantidad'),
        CheckConstraint('perfil_version >= 1', name='ck_req_version'),
        CheckConstraint("estado != 'observada' OR (comentario_gdh IS NOT NULL AND length(trim(comentario_gdh)) > 0)", name='ck_req_observacion'),
        Index('ix_req_tenant_estado', 'tenant_id', 'estado'),
        Index('ix_req_tenant_solicitante', 'tenant_id', 'solicitante_id'),
    )
    id: Mapped[UUID] = mapped_column(Uuid, primary_key=True, default=uuid4)
    tenant_id: Mapped[UUID] = mapped_column(ForeignKey('tenants.id'), index=True)
    puesto_id: Mapped[int] = mapped_column(Integer)
    unidad_id: Mapped[int] = mapped_column(Integer)
    solicitante_id: Mapped[UUID] = mapped_column(Uuid)
    solicitante_nombre: Mapped[str] = mapped_column(String(150))
    puesto_nombre: Mapped[str] = mapped_column(String(150))
    area_nombre: Mapped[str] = mapped_column(String(150))
    motivo: Mapped[str] = mapped_column(Text)
    cantidad: Mapped[int] = mapped_column(Integer)
    fecha_requerida: Mapped[date] = mapped_column(Date)
    estado: Mapped[str] = mapped_column(String(20), default='borrador')
    perfil_version: Mapped[int] = mapped_column(Integer)
    perfil_snapshot: Mapped[dict] = mapped_column(JSON)
    comentario_gdh: Mapped[str | None] = mapped_column(Text)
    revisado_por: Mapped[UUID | None] = mapped_column(Uuid)
    revisado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    enviado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
