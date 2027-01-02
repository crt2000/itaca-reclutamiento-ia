"""S6-N1: solicitudes de personal y permisos RBAC.

Revision ID: recruitment_0001
Revises: org_audit_0001
"""
from alembic import op
import sqlalchemy as sa

revision = 'recruitment_0001'
down_revision = 'org_audit_0001'
branch_labels = None
depends_on = None

GRANTS = {'gerente_unidad': ('recruitment.read', 'recruitment.request'),
          'analista_gdh': ('recruitment.read', 'recruitment.review')}


def upgrade():
    op.create_table('requerimientos',
        sa.Column('id', sa.Uuid(), nullable=False),
        sa.Column('tenant_id', sa.Uuid(), nullable=False),
        sa.Column('puesto_id', sa.Integer(), nullable=False),
        sa.Column('unidad_id', sa.Integer(), nullable=False),
        sa.Column('solicitante_id', sa.Uuid(), nullable=False),
        sa.Column('solicitante_nombre', sa.String(150), nullable=False),
        sa.Column('puesto_nombre', sa.String(150), nullable=False),
        sa.Column('area_nombre', sa.String(150), nullable=False),
        sa.Column('motivo', sa.Text(), nullable=False),
        sa.Column('cantidad', sa.Integer(), nullable=False),
        sa.Column('fecha_requerida', sa.Date(), nullable=False),
        sa.Column('estado', sa.String(20), nullable=False),
        sa.Column('perfil_version', sa.Integer(), nullable=False),
        sa.Column('perfil_snapshot', sa.JSON(), nullable=False),
        sa.Column('comentario_gdh', sa.Text(), nullable=True),
        sa.Column('revisado_por', sa.Uuid(), nullable=True),
        sa.Column('revisado_en', sa.DateTime(timezone=True), nullable=True),
        sa.Column('enviado_en', sa.DateTime(timezone=True), nullable=True),
        sa.Column('created_at', sa.DateTime(timezone=True), nullable=False),
        sa.Column('updated_at', sa.DateTime(timezone=True), nullable=False),
        sa.PrimaryKeyConstraint('id'),
        sa.UniqueConstraint('tenant_id', 'id', name='uq_requerimientos_tenant_id'),
        sa.ForeignKeyConstraint(['tenant_id'], ['tenants.id']),
        sa.ForeignKeyConstraint(['tenant_id', 'puesto_id'], ['org_puestos.tenant_id', 'org_puestos.id'], name='fk_req_puesto'),
        sa.ForeignKeyConstraint(['tenant_id', 'unidad_id'], ['org_areas.tenant_id', 'org_areas.id'], name='fk_req_unidad'),
        sa.ForeignKeyConstraint(['tenant_id', 'solicitante_id'], ['users.tenant_id', 'users.id'], name='fk_req_solicitante'),
        sa.ForeignKeyConstraint(['tenant_id', 'revisado_por'], ['users.tenant_id', 'users.id'], name='fk_req_revisor'),
        sa.CheckConstraint("estado IN ('borrador','enviada','aprobada','observada','cancelada')", name='ck_req_estado'),
        sa.CheckConstraint('cantidad BETWEEN 1 AND 50', name='ck_req_cantidad'),
        sa.CheckConstraint('perfil_version >= 1', name='ck_req_version'),
        sa.CheckConstraint("estado != 'observada' OR (comentario_gdh IS NOT NULL AND length(trim(comentario_gdh)) > 0)", name='ck_req_observacion'))
    op.create_index('ix_requerimientos_tenant_id', 'requerimientos', ['tenant_id'])
    op.create_index('ix_req_tenant_estado', 'requerimientos', ['tenant_id', 'estado'])
    op.create_index('ix_req_tenant_solicitante', 'requerimientos', ['tenant_id', 'solicitante_id'])
    # Instancias existentes reciben los permisos sin depender del bootstrap demo.
    # En una BD nueva bootstrap crea roles y completa el catálogo.
    for perm in sorted({p for permissions in GRANTS.values() for p in permissions}):
        op.execute(sa.text(f"INSERT INTO permissions (codigo) SELECT '{perm}' WHERE NOT EXISTS (SELECT 1 FROM permissions WHERE codigo = '{perm}')"))
    for role, permissions in GRANTS.items():
        for perm in permissions:
            op.execute(sa.text(f"INSERT INTO role_permissions (rol, permiso) SELECT '{role}', '{perm}' WHERE EXISTS (SELECT 1 FROM roles WHERE codigo = '{role}') AND NOT EXISTS (SELECT 1 FROM role_permissions WHERE rol = '{role}' AND permiso = '{perm}')"))


def downgrade():
    # Downgrade destruye solicitudes: respaldo obligatorio; no se borra auditoría histórica.
    op.drop_table('requerimientos')
    for perm in sorted({p for permissions in GRANTS.values() for p in permissions}):
        op.execute(sa.text(f"DELETE FROM role_permissions WHERE permiso = '{perm}'"))
        op.execute(sa.text(f"DELETE FROM permissions WHERE codigo = '{perm}'"))
