"""S6-N2 y S7-1: convocatorias generadas a partir del perfil congelado de un requerimiento aprobado."""
from datetime import datetime
from uuid import UUID, uuid4

from sqlalchemy import Boolean, CheckConstraint, DateTime, ForeignKey, ForeignKeyConstraint, Index, Integer, String, Text, UniqueConstraint, Uuid
from sqlalchemy.orm import Mapped, mapped_column

from app.core.db import Base, TimestampMixin

ESTADOS = ('borrador', 'en_revision', 'publicada', 'cerrada')


class Convocatoria(TimestampMixin, Base):
    __tablename__ = 'convocatorias'
    __table_args__ = (
        UniqueConstraint('tenant_id', 'id', name='uq_convocatorias_tenant_id'),
        # Una convocatoria por requerimiento: regenerar reemplaza los textos, no crea otra.
        UniqueConstraint('tenant_id', 'requerimiento_id', name='uq_convocatorias_requerimiento'),
        ForeignKeyConstraint(['tenant_id', 'requerimiento_id'], ['requerimientos.tenant_id', 'requerimientos.id'], name='fk_conv_requerimiento'),
        ForeignKeyConstraint(['tenant_id', 'unidad_id'], ['org_areas.tenant_id', 'org_areas.id'], name='fk_conv_unidad'),
        ForeignKeyConstraint(['tenant_id', 'creado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_creador'),
        ForeignKeyConstraint(['tenant_id', 'publicado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_publicador'),
        ForeignKeyConstraint(['tenant_id', 'cerrado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_cierre'),
        CheckConstraint("estado IN ('borrador','en_revision','publicada','cerrada')", name='ck_conv_estado'),
        CheckConstraint('perfil_version >= 1', name='ck_conv_version'),
        CheckConstraint("estado NOT IN ('publicada','cerrada') OR (publicado_por IS NOT NULL AND publicado_en IS NOT NULL)", name='ck_conv_publicada'),
        CheckConstraint("estado != 'cerrada' OR (cerrado_por IS NOT NULL AND cerrado_en IS NOT NULL)", name='ck_conv_cerrada'),
        Index('ix_conv_tenant_estado', 'tenant_id', 'estado'),
    )
    id: Mapped[UUID] = mapped_column(Uuid, primary_key=True, default=uuid4)
    tenant_id: Mapped[UUID] = mapped_column(ForeignKey('tenants.id'), index=True)
    requerimiento_id: Mapped[UUID] = mapped_column(Uuid)
    unidad_id: Mapped[int] = mapped_column(Integer)
    puesto_id: Mapped[int] = mapped_column(Integer)
    puesto_nombre: Mapped[str] = mapped_column(String(150))
    estado: Mapped[str] = mapped_column(String(20), default='borrador')
    titulo: Mapped[str] = mapped_column(String(200))
    texto_redes: Mapped[str] = mapped_column(Text)
    texto_bolsa: Mapped[str] = mapped_column(Text)
    # Versión del MOF usada para generar (la del snapshot del requerimiento).
    perfil_version: Mapped[int] = mapped_column(Integer)
    # Qué generador produjo el texto, para poder reproducirlo o comparar proveedores.
    generador: Mapped[str] = mapped_column(String(50))
    generador_version: Mapped[str] = mapped_column(String(20))
    # True cuando GDH modificó a mano algún texto generado.
    editado: Mapped[bool] = mapped_column(Boolean, default=False)
    comentario_revision: Mapped[str | None] = mapped_column(Text)
    creado_por: Mapped[UUID] = mapped_column(Uuid)
    publicado_por: Mapped[UUID | None] = mapped_column(Uuid)
    publicado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    cerrado_por: Mapped[UUID | None] = mapped_column(Uuid)
    cerrado_en: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
