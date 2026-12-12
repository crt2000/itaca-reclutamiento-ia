"""Consultas con ámbito explícito además de la defensa ORM global."""
from sqlalchemy import select
from app.modules.recruitment.models import Requerimiento


def visible(actor):
    stmt = select(Requerimiento).where(Requerimiento.tenant_id == actor.tenant_id)
    if actor.rol == 'gerente_unidad':
        return stmt.where(Requerimiento.solicitante_id == actor.id, Requerimiento.unidad_id == actor.unidad_id)
    if actor.rol == 'analista_gdh':
        # GDH recibe solicitudes al enviarse, nunca borradores privados.
        return stmt.where(Requerimiento.enviado_en.is_not(None))
    return stmt.where(False)


def get(db, actor, req_id):
    return db.scalar(visible(actor).where(Requerimiento.id == req_id))
