"""S6-N2: convocatorias generadas desde el perfil del requerimiento.

Revision ID: convocatorias_0001
Revises: recruitment_0001
"""
from alembic import op
import sqlalchemy as sa

revision = 'convocatorias_0001'
down_revision = 'recruitment_0001'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('convocatorias',
        sa.Column('id', sa.Uuid(), nullable=False),
        sa.Column('tenant_id', sa.Uuid(), nullable=False),
        sa.Column('requerimiento_id', sa.Uuid(), nullable=False),
        sa.Column('unidad_id', sa.Integer(), nullable=False),
        sa.Column('puesto_id', sa.Integer(), nullable=False),
        sa.Column('puesto_nombre', sa.String(150), nullable=False),
        sa.Column('estado', sa.String(20), nullable=False),
        sa.Column('titulo', sa.String(200), nullable=False),
        sa.Column('texto_redes', sa.Text(), nullable=False),
        sa.Column('texto_bolsa', sa.Text(), nullable=False),
        sa.Column('perfil_version', sa.Integer(), nullable=False),
        sa.Column('generador', sa.String(50), nullable=False),
        sa.Column('generador_version', sa.String(20), nullable=False),
        sa.Column('editado', sa.Boolean(), nullable=False),
        sa.Column('comentario_revision', sa.Text(), nullable=True),
        sa.Column('creado_por', sa.Uuid(), nullable=False),
        sa.Column('publicado_por', sa.Uuid(), nullable=True),
        sa.Column('publicado_en', sa.DateTime(timezone=True), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('tenant_id', 'id', name='uq_convocatorias_tenant_id'),
        sa.UniqueConstraint('tenant_id', 'requerimiento_id', name='uq_convocatorias_requerimiento'),
        sa.ForeignKeyConstraint(['tenant_id'], ['tenants.id']),
        sa.ForeignKeyConstraint(['tenant_id', 'requerimiento_id'], ['requerimientos.tenant_id', 'requerimientos.id'], name='fk_conv_requerimiento'),
        sa.ForeignKeyConstraint(['tenant_id', 'unidad_id'], ['org_areas.tenant_id', 'org_areas.id'], name='fk_conv_unidad'),
        sa.ForeignKeyConstraint(['tenant_id', 'creado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_creador'),
        sa.ForeignKeyConstraint(['tenant_id', 'publicado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_publicador'),
        sa.CheckConstraint("estado IN ('borrador','en_revision','publicada')", name='ck_conv_estado'),
        sa.CheckConstraint('perfil_version >= 1', name='ck_conv_version'),
        sa.CheckConstraint("estado != 'publicada' OR (publicado_por IS NOT NULL AND publicado_en IS NOT NULL)", name='ck_conv_publicada'))
    op.create_index('ix_convocatorias_tenant_id', 'convocatorias', ['tenant_id'])
    op.create_index('ix_conv_tenant_estado', 'convocatorias', ['tenant_id', 'estado'])


def downgrade():
    # Borra las convocatorias; la auditoría histórica se conserva.
    op.drop_table('convocatorias')
