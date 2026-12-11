"""Consultas con ámbito explícito de empresa, además de la defensa ORM global."""
from sqlalchemy import select

from app.modules.convocatorias.models import Convocatoria


def visible(actor):
    stmt = select(Convocatoria).where(Convocatoria.tenant_id == actor.tenant_id)
    if actor.rol == 'analista_gdh':
        return stmt
    if actor.rol == 'gerente_unidad':
        # El gerente consulta (sin editar) las convocatorias de su unidad.
        return stmt.where(Convocatoria.unidad_id == actor.unidad_id)
    return stmt.where(False)


def get(db, actor, conv_id):
    return db.scalar(visible(actor).where(Convocatoria.id == conv_id))


def por_requerimiento(db, tenant_id, req_id):
    return db.scalar(select(Convocatoria).where(Convocatoria.tenant_id == tenant_id, Convocatoria.requerimiento_id == req_id))
