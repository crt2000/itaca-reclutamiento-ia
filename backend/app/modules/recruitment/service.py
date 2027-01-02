"""RN-MT-01/02/03, RN-REQ-01/02/03 y RN-ORG-10.
Las escrituras autenticadas ya bloquean la fila tenant en get_current_user;
la solicitud y su auditoría se confirman en una sola transacción.
"""
from datetime import datetime, timedelta, timezone
from sqlalchemy import select

from app.core.db import utcnow
from app.core.errors import BusinessRule, Conflict, NotFound
from app.core.pagination import paginate
from app.modules.auth_tenant import audit
from app.modules.auth_tenant.models import Audit, OrgValidation
from app.modules.auth_tenant.service import commit
from app.modules.org_mof import repository as org
from app.modules.recruitment import repository as repo
from app.modules.recruitment.models import Requerimiento

FIELDS = ('puesto_id', 'unidad_id', 'solicitante_id', 'solicitante_nombre', 'puesto_nombre', 'area_nombre',
          'motivo', 'cantidad', 'fecha_requerida', 'estado', 'perfil_version', 'perfil_snapshot',
          'comentario_gdh', 'revisado_por', 'revisado_en', 'enviado_en')
MOF_FIELDS = ('mision', 'funciones_principales', 'responsabilidades', 'competencias_blandas', 'requisitos_minimos', 'requisitos_deseables', 'version')


def hoy():
    # Fecha calendario de negocio en Perú (UTC-5); instantes de auditoría en UTC.
    return datetime.now(timezone(timedelta(hours=-5))).date()


def valid_date(fecha):
    if fecha < hoy():
        raise BusinessRule('La fecha requerida no puede ser anterior a hoy.', [{'campo': 'fecha_requerida', 'motivo': 'fecha pasada'}])


def current_profile(db, tid, pid):
    puesto = org.get_puesto(db, tid, pid)
    mof = org.get_mof(db, tid, pid)
    if not puesto or not mof:
        return puesto, None, None
    area = org.get_area(db, tid, puesto.area_id)
    if not area:
        return puesto, None, None
    # El snapshot no contiene objetos ORM, credenciales ni datos del usuario.
    snapshot = {'puesto_id': puesto.id, 'puesto_nombre': puesto.nombre, 'codigo': puesto.codigo,
                'estado_puesto': puesto.estado, 'area_id': area.id, 'area_nombre': area.nombre,
                'reporta_a_puesto_id': puesto.reporta_a_puesto_id,
                'mof': {f: getattr(mof, f) for f in MOF_FIELDS},
                'procesos': org.procesos_de_puesto(db, tid, pid)}
    return puesto, mof.version, snapshot


def manager_profile(db, actor, pid):
    unit = audit.unit_for(db, actor, actor.unidad_id)
    puesto, version, profile = current_profile(db, actor.tenant_id, pid)
    if not puesto:
        raise NotFound('Puesto no encontrado.')
    # Resolver todos los ancestros. No confiar en el puesto_id recibido ni en el frontend.
    current = puesto.area_id
    seen = set()
    active = True
    root_id = None
    while current is not None and current not in seen:
        seen.add(current)
        area = org.get_area(db, actor.tenant_id, current)
        if not area:
            break
        active = active and area.activo
        if area.area_padre_id is None:
            root_id = area.id
            break
        current = area.area_padre_id
    if root_id != unit.id:
        raise NotFound('Puesto no encontrado.')
    if puesto.estado != 'activo' or not active:
        raise BusinessRule('RN-REQ-03: el puesto y su jerarquía deben estar activos.')
    if profile is None:
        raise BusinessRule('El puesto no tiene perfil MOF.')
    validation = db.get(OrgValidation, (actor.tenant_id, unit.id))
    if not validation or validation.estado != 'validado':
        raise Conflict('RN-REQ-03: valida el organigrama de tu unidad antes de solicitar personal.')
    return unit, version, profile


def output(db, row):
    _, version, profile = current_profile(db, row.tenant_id, row.puesto_id)
    result = {f: getattr(row, f) for f in FIELDS}
    result.update(id=row.id, tenant_id=row.tenant_id, created_at=row.created_at, updated_at=row.updated_at,
                  perfil_actual_version=version, perfil_desactualizado=profile != row.perfil_snapshot)
    return result


def get(db, actor, req_id):
    if actor.rol == 'gerente_unidad':
        audit.unit_for(db, actor, actor.unidad_id)
    row = repo.get(db, actor, req_id)
    if not row:
        raise NotFound('Solicitud no encontrada.')
    return row


def list_rows(db, actor, page, estado=None, mias=False, puesto_id=None):
    if actor.rol == 'gerente_unidad':
        audit.unit_for(db, actor, actor.unidad_id)
    stmt = repo.visible(actor)
    if estado:
        stmt = stmt.where(Requerimiento.estado == estado)
    if mias:
        stmt = stmt.where(Requerimiento.solicitante_id == actor.id)
    if puesto_id is not None:
        stmt = stmt.where(Requerimiento.puesto_id == puesto_id)
    result = paginate(db, stmt.order_by(Requerimiento.created_at.desc(), Requerimiento.id), page)
    result['items'] = [output(db, row) for row in result['items']]
    return result


def before(row):
    return {f: getattr(row, f) for f in FIELDS}


def save(db, actor, row, old=None):
    db.flush()
    for f in FIELDS:
        value = getattr(row, f)
        prior = None if old is None else old[f]
        if prior != value:
            audit.record(db, actor, 'crear' if old is None else 'editar', 'requerimiento', row.id,
                         row.puesto_nombre, f, prior, value, row.unidad_id)
    commit(db)
    return output(db, row)


def verify_version(received, version):
    if received is not None and received != version:
        raise Conflict('El perfil MOF cambió. Recarga el puesto y confirma la versión vigente.')


def create(db, actor, data):
    unit, version, profile = manager_profile(db, actor, data.puesto_id)
    valid_date(data.fecha_requerida)
    verify_version(data.perfil_version, version)
    row = Requerimiento(tenant_id=actor.tenant_id, unidad_id=unit.id, puesto_id=data.puesto_id,
                        solicitante_id=actor.id, solicitante_nombre=actor.nombre,
                        puesto_nombre=profile['puesto_nombre'], area_nombre=profile['area_nombre'],
                        motivo=data.motivo, cantidad=data.cantidad, fecha_requerida=data.fecha_requerida,
                        perfil_version=version, perfil_snapshot=profile, estado='borrador')
    db.add(row)
    return save(db, actor, row)


def ensure_state(row, allowed):
    if row.estado not in allowed:
        raise Conflict(f'La acción no está permitida en estado {row.estado}.')


def edit(db, actor, req_id, data):
    row = get(db, actor, req_id)
    ensure_state(row, ('borrador', 'observada'))
    old = before(row)
    _, version, profile = manager_profile(db, actor, row.puesto_id)
    values = data.model_dump(exclude_unset=True)
    if 'perfil_version' in values:
        verify_version(values.pop('perfil_version'), version)
        row.perfil_version = version
        row.perfil_snapshot = profile
        row.puesto_nombre = profile['puesto_nombre']
        row.area_nombre = profile['area_nombre']
    for key, value in values.items():
        setattr(row, key, value)
    valid_date(row.fecha_requerida)
    return save(db, actor, row, old)


def send(db, actor, req_id):
    row = get(db, actor, req_id)
    ensure_state(row, ('borrador', 'observada'))
    _, version, profile = manager_profile(db, actor, row.puesto_id)
    valid_date(row.fecha_requerida)
    if version != row.perfil_version or profile != row.perfil_snapshot:
        raise Conflict('El perfil cambió. Recarga el MOF y actualiza perfil_version antes de enviar.')
    old = before(row)
    row.estado = 'enviada'
    row.enviado_en = utcnow()
    row.comentario_gdh = None
    row.revisado_por = None
    row.revisado_en = None
    return save(db, actor, row, old)


def review(db, actor, req_id, estado, comentario):
    row = get(db, actor, req_id)
    ensure_state(row, ('enviada',))
    old = before(row)
    row.estado = estado
    row.comentario_gdh = comentario
    row.revisado_por = actor.id
    row.revisado_en = utcnow()
    return save(db, actor, row, old)


def cancel(db, actor, req_id):
    row = get(db, actor, req_id)
    ensure_state(row, ('borrador', 'enviada'))
    old = before(row)
    row.estado = 'cancelada'
    return save(db, actor, row, old)


def history(db, actor, req_id, page):
    row = get(db, actor, req_id)
    stmt = select(Audit).where(Audit.tenant_id == actor.tenant_id, Audit.entidad == 'requerimiento', Audit.entidad_id == str(row.id))
    result = paginate(db, stmt.order_by(Audit.fecha.desc(), Audit.id), page)
    result['items'] = [{'id': a.id, 'fecha': a.fecha, 'usuario': {'id': a.user_id, 'nombre': a.usuario_nombre},
                        'accion': a.accion, 'entidad': a.entidad, 'entidad_id': a.entidad_id, 'entidad_nombre': a.entidad_nombre,
                        'campo': a.campo, 'valor_anterior': a.valor_anterior, 'valor_nuevo': a.valor_nuevo, 'unidad_id': a.unidad_id}
                       for a in result['items']]
    return result
