"""Auditoría transaccional de las rutas org_mof; snapshots limitados al tenant.
Se toma el estado previo bajo bloqueo del tenant y se compara antes del commit.
"""
from datetime import date, datetime, time, timedelta, timezone
from sqlalchemy import select
from app.core.db import utcnow
from app.core.errors import Conflict, NotFound, BusinessRule
from fastapi import HTTPException
from app.modules.auth_tenant.models import Audit, OrgValidation
from app.modules.org_mof.models import Area, Puesto, PuestoMOF, PuestoProceso, ProcesoMapro

FIELDS={Area:('nombre','codigo','tipo','descripcion','area_padre_id','activo'),
        Puesto:('nombre','codigo','area_id','reporta_a_puesto_id','estado'),
        PuestoMOF:('mision','funciones_principales','responsabilidades','competencias_blandas','requisitos_minimos','requisitos_deseables','version')}

def snapshot(db,tid):
    result={}
    for model,fields in FIELDS.items():
        for obj in db.scalars(select(model).where(model.tenant_id==tid).execution_options(populate_existing=True)):
            id=obj.puesto_id if model is PuestoMOF else obj.id
            key=('area' if model is Area else 'puesto',id)
            if model is PuestoMOF:
                result[key].update({'mof.'+f:getattr(obj,f) for f in fields})
            else:
                result[key]={f:getattr(obj,f) for f in fields}
    codes={p.id:p.codigo for p in db.scalars(select(ProcesoMapro).where(ProcesoMapro.tenant_id==tid))}
    for link in db.scalars(select(PuestoProceso).where(PuestoProceso.tenant_id==tid)):
        result[('puesto',link.puesto_id)].setdefault('procesos',[]).append(f'{codes[link.proceso_id]}: {link.rol}')
    for key,row in result.items():
        if key[0]=='puesto':row['procesos']=sorted(row.get('procesos',[]))
    return result

def root(snapshot,key):
    if key not in snapshot:return None
    id=key[1] if key[0]=='area' else snapshot[key]['area_id']
    seen=set()
    while id is not None and id not in seen:
        seen.add(id); row=snapshot.get(('area',id))
        if not row:return None
        if row['area_padre_id'] is None:
            return id if row['tipo']=='unidad_negocio' else None
        id=row['area_padre_id']
    return None

def text_value(value):
    if value is None:return None
    if isinstance(value,list):return '; '.join(str(x) for x in value)
    if isinstance(value,dict):return '; '.join(f'{k}={text_value(v)}' for k,v in value.items())
    if isinstance(value,bool):return 'true' if value else 'false'
    return str(value)

def record(db,user,action,entity,id,name,field=None,old=None,new=None,unit=None):
    db.add(Audit(tenant_id=user.tenant_id,user_id=user.id,usuario_nombre=user.nombre,accion=action,
        entidad=entity,entidad_id=str(id),entidad_nombre=name,campo=field,valor_anterior=text_value(old),
        valor_nuevo=text_value(new),unidad_id=unit))

def begin(db,user):
    db.info['org_audit']=(user,snapshot(db,user.tenant_id))

def before_commit(db,import_name=None):
    ctx=db.info.pop('org_audit',None)
    if ctx is None:return
    user,before=ctx;tid=user.tenant_id
    db.flush()
    after=snapshot(db,tid)
    affected=set()
    for key in sorted(before.keys() | after.keys()):
        old,new=before.get(key),after.get(key)
        if old==new:continue
        old_unit,new_unit=root(before,key),root(after,key)
        affected.update(x for x in (old_unit,new_unit) if x is not None)
        unit=new_unit if new_unit is not None else old_unit
        name=(new or old)['nombre']
        if old is None or new is None:
            record(db,user,'crear' if old is None else 'eliminar',key[0],key[1],name,old=old,new=new,unit=unit)
        else:
            for f in sorted(old.keys() | new.keys()):
                if old.get(f)!=new.get(f):
                    record(db,user,'editar',key[0],key[1],name,f,old.get(f),new.get(f),unit)
    # Cambios de jerarquía pueden mover descendientes: incluir sus unidades de origen/destino.
    for key in before.keys() & after.keys():
        a,b=root(before,key),root(after,key)
        if a!=b:affected.update(x for x in (a,b) if x is not None)
    for unit in sorted(affected):
        v=db.get(OrgValidation,(tid,unit))
        if v is None and root(after,('area',unit))==unit:
            db.add(OrgValidation(tenant_id=tid,unidad_id=unit,estado='borrador',revision=2 if ('area',unit) in before else 1))
        elif v:
            was=v.estado
            v.revision+=1;v.estado='borrador';v.validado_por=None;v.validado_en=None
            if was=='validado':
                record(db,user,'editar','organigrama',unit,(after.get(('area',unit)) or before.get(('area',unit)) or {}).get('nombre','Organigrama'),
                    'estado','validado','borrador',unit)
    if import_name:
        record(db,user,'importar','organigrama','importacion',import_name)
    db.flush()

def unit_for(db,user,unit):
    if user.rol=='gerente_unidad' and user.unidad_id!=unit:
        raise NotFound('Unidad no encontrada o no asignada.')
    a=db.scalar(select(Area).where(Area.tenant_id==user.tenant_id,Area.id==unit,Area.tipo=='unidad_negocio',Area.area_padre_id.is_(None),Area.activo.is_(True)))
    if not a:raise NotFound('Unidad no encontrada.')
    return a

def status_for(db,user,unit):
    unit_for(db,user,unit)
    v=db.get(OrgValidation,(user.tenant_id,unit))
    return {'unidad_id':unit,'estado':v.estado if v else 'borrador','validado_por':v.validado_por if v else None,
        'validado_en':v.validado_en if v else None,'revision':v.revision if v else 1}

def validate(db,user,data):
    a=unit_for(db,user,data.unidad_id)
    key=(user.tenant_id,a.id);v=db.get(OrgValidation,key)
    if v is None:
        v=OrgValidation(tenant_id=user.tenant_id,unidad_id=a.id,revision=1,estado='borrador');db.add(v)
    if data.revision is not None and data.revision!=v.revision:
        raise Conflict('El organigrama cambió; vuelve a consultarlo.')
    if v.estado=='validado':return status_for(db,user,a.id)
    v.estado='validado';v.validado_por=user.id;v.validado_en=utcnow()
    record(db,user,'validar','organigrama',a.id,a.nombre,'estado','borrador','validado',a.id)
    db.commit();return status_for(db,user,a.id)
