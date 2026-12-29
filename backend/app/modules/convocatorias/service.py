"""S6-N2 y S7-1: convocatoria a partir del perfil, enlaces por canal y pieza gráfica.

Flujo: requerimiento aprobado → borrador (generado) → en_revision → publicada → cerrada.
- Solo GDH genera, edita, envía a revisión, devuelve y publica. El gerente solo consulta su unidad.
- Se genera desde `perfil_snapshot` del requerimiento (RN-ORG-10): reproducible aunque el MOF cambie.
- Si el MOF cambió después de aprobar, se avisa con `perfil_desactualizado` y publicar exige
  confirmar `perfil_revisado`.
- No se publica un texto con requisitos discriminatorios (RN-CON-02, `revision_texto`).
- Los enlaces por canal (?f=) solo existen mientras está publicada (RN-CON-03 y RN-CON-04).
- Cada cambio queda en la auditoría (entidad 'convocatoria') en la misma transacción.
"""
from sqlalchemy import select

from app.core.db import utcnow
from app.core.errors import BusinessRule, Conflict, NotFound
from app.core.pagination import paginate
from app.modules.auth_tenant import audit
from app.modules.auth_tenant.configuration import effective
from app.modules.auth_tenant.models import Audit, BaseConfig, Tenant
from app.modules.auth_tenant.service import commit
from app.modules.convocatorias import enlaces, repository as repo
from app.modules.convocatorias.generador import Entrada, obtener_generador
from app.modules.convocatorias.models import Convocatoria
from app.modules.convocatorias.pieza import Contenido, generar_pieza, leer_marca
from app.modules.convocatorias.revision_texto import criterios, revisar
from app.modules.recruitment import repository as req_repo
from app.modules.recruitment.models import Requerimiento
from app.modules.recruitment.service import current_profile

FIELDS = ('requerimiento_id', 'unidad_id', 'puesto_id', 'puesto_nombre', 'estado', 'titulo', 'texto_redes',
          'texto_bolsa', 'perfil_version', 'generador', 'generador_version', 'editado', 'comentario_revision',
          'creado_por', 'publicado_por', 'publicado_en', 'cerrado_por', 'cerrado_en')
EDITABLE = ('borrador', 'en_revision')


def _requerimiento(db, row):
    return db.scalar(select(Requerimiento).where(Requerimiento.tenant_id == row.tenant_id, Requerimiento.id == row.requerimiento_id))


def _estado_perfil(db, req):
    _, version, profile = current_profile(db, req.tenant_id, req.puesto_id)
    return version, profile != req.perfil_snapshot


def _alertas(row):
    return revisar({f: getattr(row, f) for f in ('titulo', 'texto_redes', 'texto_bolsa')})


def _empresa(db, tenant_id):
    return db.scalar(select(Tenant.nombre).where(Tenant.id == tenant_id))


def output(db, row):
    req = _requerimiento(db, row)
    version, desactualizado = _estado_perfil(db, req)
    result = {f: getattr(row, f) for f in FIELDS}
    result.update(id=row.id, tenant_id=row.tenant_id, cantidad=req.cantidad, fecha_requerida=req.fecha_requerida,
                  perfil_actual_version=version, perfil_desactualizado=desactualizado,
                  alertas_texto=_alertas(row),
                  created_at=row.created_at, updated_at=row.updated_at)
    return result


def _generar(db, req):
    generador = obtener_generador()
    resultado = generador.generar(Entrada(empresa=_empresa(db, req.tenant_id), perfil=req.perfil_snapshot,
                                          cantidad=req.cantidad, fecha_requerida=req.fecha_requerida))
    return generador, resultado


def _aplicar(row, generador, resultado):
    row.titulo = resultado.titulo
    row.texto_redes = resultado.texto_redes
    row.texto_bolsa = resultado.texto_bolsa
    row.generador = generador.nombre
    row.generador_version = generador.version
    row.editado = False


def get(db, actor, conv_id):
    if actor.rol == 'gerente_unidad':
        audit.unit_for(db, actor, actor.unidad_id)
    row = repo.get(db, actor, conv_id)
    if not row:
        raise NotFound('Convocatoria no encontrada.')
    return row


def list_rows(db, actor, page, estado=None, requerimiento_id=None):
    if actor.rol == 'gerente_unidad':
        audit.unit_for(db, actor, actor.unidad_id)
    stmt = repo.visible(actor)
    if estado:
        stmt = stmt.where(Convocatoria.estado == estado)
    if requerimiento_id is not None:
        stmt = stmt.where(Convocatoria.requerimiento_id == requerimiento_id)
    result = paginate(db, stmt.order_by(Convocatoria.created_at.desc(), Convocatoria.id), page)
    result['items'] = [output(db, row) for row in result['items']]
    return result


def _before(row):
    return {f: getattr(row, f) for f in FIELDS}


def _save(db, actor, row, old=None, accion=None):
    db.flush()
    for f in FIELDS:
        value = getattr(row, f)
        prior = None if old is None else old[f]
        if prior != value:
            audit.record(db, actor, accion or ('crear' if old is None else 'editar'), 'convocatoria', row.id,
                         row.titulo, f, prior, value, row.unidad_id)
    commit(db)
    return output(db, row)


def _ensure_state(row, allowed):
    if row.estado not in allowed:
        raise Conflict(f'La acción no está permitida en estado {row.estado}.')


def create(db, actor, data):
    req = req_repo.get(db, actor, data.requerimiento_id)
    if not req:
        raise NotFound('Solicitud no encontrada.')
    if req.estado != 'aprobada':
        raise Conflict('Solo se genera la convocatoria de una solicitud aprobada por GDH.')
    if repo.por_requerimiento(db, actor.tenant_id, req.id):
        raise Conflict('La solicitud ya tiene una convocatoria. Edítala o regenérala.')
    generador, resultado = _generar(db, req)
    row = Convocatoria(tenant_id=actor.tenant_id, requerimiento_id=req.id, unidad_id=req.unidad_id,
                       puesto_id=req.puesto_id, puesto_nombre=req.puesto_nombre, estado='borrador',
                       perfil_version=req.perfil_version, creado_por=actor.id)
    _aplicar(row, generador, resultado)
    db.add(row)
    return _save(db, actor, row)


def edit(db, actor, conv_id, data):
    row = get(db, actor, conv_id)
    _ensure_state(row, EDITABLE)
    old = _before(row)
    values = data.model_dump(exclude_unset=True)
    for key, value in values.items():
        setattr(row, key, value)
    if any(old[k] != getattr(row, k) for k in values):
        row.editado = True
    return _save(db, actor, row, old)


def regenerate(db, actor, conv_id):
    row = get(db, actor, conv_id)
    _ensure_state(row, ('borrador',))
    old = _before(row)
    generador, resultado = _generar(db, _requerimiento(db, row))
    _aplicar(row, generador, resultado)
    return _save(db, actor, row, old)


def send_to_review(db, actor, conv_id):
    row = get(db, actor, conv_id)
    _ensure_state(row, ('borrador',))
    old = _before(row)
    row.estado = 'en_revision'
    row.comentario_revision = None
    return _save(db, actor, row, old)


def return_to_draft(db, actor, conv_id, comentario):
    row = get(db, actor, conv_id)
    _ensure_state(row, ('en_revision',))
    old = _before(row)
    row.estado = 'borrador'
    row.comentario_revision = comentario
    return _save(db, actor, row, old)


def publish(db, actor, conv_id, perfil_revisado):
    row = get(db, actor, conv_id)
    _ensure_state(row, ('en_revision',))
    _, desactualizado = _estado_perfil(db, _requerimiento(db, row))
    if desactualizado and not perfil_revisado:
        raise Conflict('El perfil MOF cambió después de aprobar la solicitud. Revisa el texto y confirma con perfil_revisado=true.')
    alertas = _alertas(row)
    if alertas:
        raise BusinessRule('RN-CON-02: el texto tiene requisitos discriminatorios. Corrígelo antes de publicar.',
                           [{'campo': a['campo'], 'motivo': f"{a['criterio']}: {a['fragmento']}"} for a in alertas])
    old = _before(row)
    row.estado = 'publicada'
    row.publicado_por = actor.id
    row.publicado_en = utcnow()
    return _save(db, actor, row, old, accion='publicar')


def close(db, actor, conv_id):
    row = get(db, actor, conv_id)
    _ensure_state(row, ('publicada',))
    old = _before(row)
    row.estado = 'cerrada'
    row.cerrado_por = actor.id
    row.cerrado_en = utcnow()
    return _save(db, actor, row, old, accion='cerrar')


def links(db, actor, conv_id):
    row = get(db, actor, conv_id)
    if row.estado != 'publicada':
        raise Conflict(f'Solo una convocatoria publicada tiene enlaces. Estado actual: {row.estado}.')
    return {'convocatoria_id': row.id, 'enlaces': enlaces.enlaces(row.id)}


def artwork(db, actor, conv_id, formato):
    row = get(db, actor, conv_id)
    if row.estado == 'cerrada':
        raise Conflict('La convocatoria está cerrada.')
    req = _requerimiento(db, row)
    mof = req.perfil_snapshot.get('mof') or {}

    def publicables(clave):
        # RN-CON-02 también en la imagen: el MOF puede traer requisitos que no se deben publicar.
        return [str(x).strip() for x in mof.get(clave) or [] if str(x).strip() and not criterios(str(x))]

    marca = effective(db, row.tenant_id, 'marca')['valor'] if db.get(BaseConfig, 'marca') else {}
    return generar_pieza(Contenido(
        empresa=_empresa(db, row.tenant_id), puesto=row.puesto_nombre, area=req.area_nombre, vacantes=req.cantidad,
        requisitos=publicables('requisitos_minimos'), funciones=publicables('funciones_principales'),
        borrador=row.estado != 'publicada'), leer_marca(marca), formato)


def history(db, actor, conv_id, page):
    row = get(db, actor, conv_id)
    stmt = select(Audit).where(Audit.tenant_id == actor.tenant_id, Audit.entidad == 'convocatoria', Audit.entidad_id == str(row.id))
    result = paginate(db, stmt.order_by(Audit.fecha.desc(), Audit.id), page)
    result['items'] = [{'id': a.id, 'fecha': a.fecha, 'usuario': {'id': a.user_id, 'nombre': a.usuario_nombre},
                        'accion': a.accion, 'entidad': a.entidad, 'entidad_id': a.entidad_id, 'entidad_nombre': a.entidad_nombre,
                        'campo': a.campo, 'valor_anterior': a.valor_anterior, 'valor_nuevo': a.valor_nuevo, 'unidad_id': a.unidad_id}
                       for a in result['items']]
    return result
