"""S7-1: cierre de convocatorias (RN-CON-04) y configuración base `marca` para la pieza gráfica.

Revision ID: convocatorias_0002
Revises: convocatorias_0001
"""
from datetime import datetime, timezone

from alembic import op
import sqlalchemy as sa

revision = 'convocatorias_0002'
down_revision = 'convocatorias_0001'
branch_labels = None
depends_on = None

ESTADOS_ANTES = "estado IN ('borrador','en_revision','publicada')"
ESTADOS_AHORA = "estado IN ('borrador','en_revision','publicada','cerrada')"
PUBLICADA_ANTES = "estado != 'publicada' OR (publicado_por IS NOT NULL AND publicado_en IS NOT NULL)"
PUBLICADA_AHORA = "estado NOT IN ('publicada','cerrada') OR (publicado_por IS NOT NULL AND publicado_en IS NOT NULL)"
CERRADA = "estado != 'cerrada' OR (cerrado_por IS NOT NULL AND cerrado_en IS NOT NULL)"
MARCA = {'color_primario': '#1F4E79', 'logo_base64': None}

config = sa.table('configuracion_base', sa.column('clave', sa.String), sa.column('valor', sa.JSON), sa.column('version', sa.Integer),
                  sa.column('created_at', sa.DateTime(timezone=True)), sa.column('updated_at', sa.DateTime(timezone=True)))


def _tabla(estados, publicada, cierre):
    """Definición completa para SQLite, que recrea la tabla y no refleja los CHECK."""
    extra = [sa.Column('cerrado_por', sa.Uuid(), nullable=True), sa.Column('cerrado_en', sa.DateTime(timezone=True), nullable=True),
             sa.ForeignKeyConstraint(['tenant_id', 'cerrado_por'], ['users.tenant_id', 'users.id'], name='fk_conv_cierre'),
             sa.CheckConstraint(CERRADA, name='ck_conv_cerrada')] if cierre else []
    return sa.Table('convocatorias', sa.MetaData(),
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
        sa.CheckConstraint(estados, name='ck_conv_estado'),
        sa.CheckConstraint('perfil_version >= 1', name='ck_conv_version'),
        sa.CheckConstraint(publicada, name='ck_conv_publicada'),
        sa.Index('ix_convocatorias_tenant_id', 'tenant_id'),
        sa.Index('ix_conv_tenant_estado', 'tenant_id', 'estado'), *extra)


def upgrade():
    with op.batch_alter_table('convocatorias', copy_from=_tabla(ESTADOS_ANTES, PUBLICADA_ANTES, False)) as t:
        t.add_column(sa.Column('cerrado_por', sa.Uuid(), nullable=True))
        t.add_column(sa.Column('cerrado_en', sa.DateTime(timezone=True), nullable=True))
        t.create_foreign_key('fk_conv_cierre', 'users', ['tenant_id', 'cerrado_por'], ['tenant_id', 'id'])
        t.drop_constraint('ck_conv_estado', type_='check')
        t.create_check_constraint('ck_conv_estado', ESTADOS_AHORA)
        t.drop_constraint('ck_conv_publicada', type_='check')
        t.create_check_constraint('ck_conv_publicada', PUBLICADA_AHORA)
        t.create_check_constraint('ck_conv_cerrada', CERRADA)
    # Sin la clave base, la empresa no puede guardar su logo y color (PUT /configuracion/empresa/marca).
    bind = op.get_bind()
    if not bind.execute(sa.select(config.c.clave).where(config.c.clave == 'marca')).first():
        ahora = datetime.now(timezone.utc)
        bind.execute(config.insert().values(clave='marca', valor=MARCA, version=1, created_at=ahora, updated_at=ahora))


def downgrade():
    # Las cerradas vuelven a 'publicada'. La clave 'marca' se conserva: las empresas pueden tener su logo guardado.
    op.execute("UPDATE convocatorias SET estado = 'publicada' WHERE estado = 'cerrada'")
    with op.batch_alter_table('convocatorias', copy_from=_tabla(ESTADOS_AHORA, PUBLICADA_AHORA, True)) as t:
        t.drop_constraint('ck_conv_cerrada', type_='check')
        t.drop_constraint('ck_conv_publicada', type_='check')
        t.create_check_constraint('ck_conv_publicada', PUBLICADA_ANTES)
        t.drop_constraint('ck_conv_estado', type_='check')
        t.create_check_constraint('ck_conv_estado', ESTADOS_ANTES)
        t.drop_constraint('fk_conv_cierre', type_='foreignkey')
        t.drop_column('cerrado_en')
        t.drop_column('cerrado_por')
