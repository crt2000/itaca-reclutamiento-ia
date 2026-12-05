"""Auditoría y validación por unidad.

Revision ID: org_audit_0001
Revises: auth_tenant_0001
"""
from alembic import op
import sqlalchemy as sa

revision = 'org_audit_0001'
down_revision = 'auth_tenant_0001'
branch_labels = None
depends_on = None


def upgrade():
    op.create_table('org_auditoria',
    sa.Column('id', sa.Uuid(), nullable=False),
    sa.Column('tenant_id', sa.Uuid(), nullable=False),
    sa.Column('user_id', sa.Uuid(), nullable=False),
    sa.Column('usuario_nombre', sa.String(length=150), nullable=False),
    sa.Column('fecha', sa.DateTime(timezone=True), nullable=False),
    sa.Column('accion', sa.String(length=20), nullable=False),
    sa.Column('entidad', sa.String(length=20), nullable=False),
    sa.Column('entidad_id', sa.String(length=64), nullable=False),
    sa.Column('entidad_nombre', sa.String(length=255), nullable=False),
    sa.Column('unidad_id', sa.Integer(), nullable=True),
    sa.Column('campo', sa.String(length=80), nullable=True),
    sa.Column('valor_anterior', sa.Text(), nullable=True),
    sa.Column('valor_nuevo', sa.Text(), nullable=True),
    sa.ForeignKeyConstraint(['tenant_id', 'user_id'], ['users.tenant_id', 'users.id'], name='fk_audit_user'),
    sa.ForeignKeyConstraint(['tenant_id'], ['tenants.id'], ),
    sa.PrimaryKeyConstraint('id')
    )
    with op.batch_alter_table('org_auditoria', schema=None) as batch_op:
        batch_op.create_index(batch_op.f('ix_org_auditoria_fecha'), ['fecha'], unique=False)
        batch_op.create_index(batch_op.f('ix_org_auditoria_tenant_id'), ['tenant_id'], unique=False)
        batch_op.create_index(batch_op.f('ix_org_auditoria_unidad_id'), ['unidad_id'], unique=False)

    op.create_table('org_validaciones',
    sa.Column('tenant_id', sa.Uuid(), nullable=False),
    sa.Column('unidad_id', sa.Integer(), nullable=False),
    sa.Column('estado', sa.String(length=20), nullable=False),
    sa.Column('validado_por', sa.Uuid(), nullable=True),
    sa.Column('validado_en', sa.DateTime(timezone=True), nullable=True),
    sa.Column('revision', sa.Integer(), nullable=False),
    sa.CheckConstraint("estado IN ('borrador','validado')", name='ck_org_validacion_estado'),
    sa.ForeignKeyConstraint(['tenant_id', 'unidad_id'], ['org_areas.tenant_id', 'org_areas.id'], name='fk_validacion_unidad', ondelete='CASCADE'),
    sa.ForeignKeyConstraint(['tenant_id', 'validado_por'], ['users.tenant_id', 'users.id'], name='fk_validacion_user'),
    sa.ForeignKeyConstraint(['tenant_id'], ['tenants.id'], ),
    sa.PrimaryKeyConstraint('tenant_id', 'unidad_id')
    )


def downgrade():
    op.drop_table('org_validaciones')
    with op.batch_alter_table('org_auditoria', schema=None) as batch_op:
        batch_op.drop_index(batch_op.f('ix_org_auditoria_unidad_id'))
        batch_op.drop_index(batch_op.f('ix_org_auditoria_tenant_id'))
        batch_op.drop_index(batch_op.f('ix_org_auditoria_fecha'))

    op.drop_table('org_auditoria')
