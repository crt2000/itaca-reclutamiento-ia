from datetime import date, datetime, time, timedelta, timezone
from typing import Literal
from uuid import UUID
from fastapi import APIRouter, Depends, HTTPException, Response, Query
from sqlalchemy import select, or_, func
from sqlalchemy.orm import Session
from app.core.db import get_db
from app.core.errors import BusinessRule, NotFound
from app.core.pagination import Page, PageParams, paginate
from app.modules.auth_tenant import service as svc, schemas as s, audit, configuration
from app.modules.auth_tenant.models import Audit, BaseConfig, TenantConfig, PositionConfig, Consent, Tenant, User
from app.modules.auth_tenant.security import require, get_current_user
from app.modules.org_mof.models import Area, Puesto
from app.modules.org_mof.service import descendientes

router=APIRouter(responses={401:{'description':'Sesión inválida'},403:{'description':'Sin permiso'},404:{'description':'No encontrado'},409:{'description':'Conflicto'}})
Db=Depends(get_db)
SA=Depends(require('tenants.manage'))
ADMIN=Depends(require('users.manage'))
GLOBAL=Depends(require('config.global'))
CONFIG_READ=Depends(require('config.read'))
CONFIG_WRITE=Depends(require('config.write'))
CONSENT=Depends(require('consent.own'))
AUDIT=Depends(require('audit.read'))
ORG=Depends(require('org.read'))
VALIDATE=Depends(require('org.validate'))

@router.post('/auth/login',response_model=s.TokenOut,tags=['Autenticación'])
def login(data:s.Login,db:Session=Db):return svc.login(db,data)

@router.post('/auth/refresh',response_model=s.TokenOut,tags=['Autenticación'])
def refresh(data:s.Refresh,db:Session=Db):return svc.refresh(db,data.refresh_token)

@router.post('/auth/logout',status_code=204,tags=['Autenticación'])
def logout(data:s.Refresh,db:Session=Db):
    svc.logout(db,data.refresh_token);return Response(status_code=204)

@router.post('/auth/activar',status_code=204,tags=['Autenticación'])
def activar(data:s.Activate,db:Session=Db):
    svc.activate(db,data);return Response(status_code=204)

@router.get('/auth/me',response_model=s.UserOut,tags=['Autenticación'])
def me(user:User=Depends(get_current_user)):return user

@router.get('/tenants',response_model=Page[s.TenantOut],tags=['Empresas'])
def tenants(q:str|None=None,page:PageParams=Depends(),db:Session=Db,actor:User=SA):
    stmt=select(Tenant).where(Tenant.interna.is_(False))
    if q:
        like=f'%{q.strip().lower()}%';stmt=stmt.where(or_(func.lower(Tenant.nombre).like(like),Tenant.ruc.like(like)))
    out=paginate(db,stmt.order_by(Tenant.nombre,Tenant.id),page)
    out['items']=[svc.tenant_out(db,t) for t in out['items']];return out

@router.post('/tenants',status_code=201,response_model=s.TenantOut,tags=['Empresas'])
def create_tenant(data:s.TenantCreate,db:Session=Db,actor:User=SA):return svc.create_tenant(db,data)

@router.post('/tenants/{id}/administrador',status_code=201,response_model=s.TenantOut,tags=['Empresas'])
def admin(id:UUID,data:s.AdminCreate,db:Session=Db,actor:User=SA):return svc.assign_admin(db,id,data)

@router.put('/tenants/{id}/licencia',response_model=s.TenantOut,tags=['Empresas'])
def license(id:UUID,data:s.LicenseIn,db:Session=Db,actor:User=SA):return svc.set_license(db,id,data)

@router.get('/usuarios',response_model=Page[s.UserOut],tags=['Usuarios'])
def users(q:str|None=None,rol:s.RoleCode|None=None,page:PageParams=Depends(),db:Session=Db,actor:User=ADMIN):
    stmt=select(User).where(User.tenant_id==actor.tenant_id)
    if q:
        like=f'%{q.strip().lower()}%';stmt=stmt.where(or_(func.lower(User.nombre).like(like),User.email.like(like)))
    if rol:stmt=stmt.where(User.rol==rol)
    return paginate(db,stmt.order_by(User.nombre,User.id),page)

@router.post('/usuarios',status_code=201,response_model=s.UserOut,tags=['Usuarios'])
def create_user(data:s.UserCreate,db:Session=Db,actor:User=ADMIN):return svc.new_user(db,actor.tenant_id,data,data.rol)

@router.patch('/usuarios/{id}',response_model=s.UserOut,tags=['Usuarios'])
def update_user(id:UUID,data:s.UserUpdate,db:Session=Db,actor:User=ADMIN):return svc.update_user(db,actor,id,data)

@router.put('/configuracion/base/{clave}',response_model=s.ConfigOut,tags=['Configuración'])
def put_base(clave:s.Key,data:s.ConfigIn,db:Session=Db,actor:User=GLOBAL):
    base=db.get(BaseConfig,clave)
    if base is None:
        base=BaseConfig(clave=clave,valor=data.valor,version=1);db.add(base)
    else:base.valor=data.valor;base.version+=1
    svc.commit(db);return base

@router.get('/configuracion/base',response_model=list[s.ConfigOut],tags=['Configuración'])
def list_base(db:Session=Db,actor:User=GLOBAL):return list(db.scalars(select(BaseConfig).order_by(BaseConfig.clave)))

@router.put('/configuracion/empresa/{clave}',response_model=s.ConfigOut,tags=['Configuración'])
def put_config(clave:s.Key,data:s.ConfigIn,db:Session=Db,actor:User=CONFIG_WRITE):
    if db.get(BaseConfig,clave) is None:raise NotFound('Configuración no encontrada.')
    row=db.get(TenantConfig,(actor.tenant_id,clave))
    if row is None:db.add(TenantConfig(tenant_id=actor.tenant_id,clave=clave,valor=data.valor))
    else:row.valor=data.valor
    svc.commit(db);return configuration.effective(db,actor.tenant_id,clave)

def config_position(db,actor,puesto_id):
    p=db.scalar(select(Puesto).where(Puesto.tenant_id==actor.tenant_id,Puesto.id==puesto_id))
    if not p:raise NotFound('Puesto no encontrado.')
    if actor.rol=='gerente_unidad':
        audit.unit_for(db,actor,actor.unidad_id)
        parents=dict(db.execute(select(Area.id,Area.area_padre_id).where(Area.tenant_id==actor.tenant_id)).all())
        if p.area_id not in descendientes(parents,actor.unidad_id):raise NotFound('Puesto no encontrado.')
    return p

@router.put('/configuracion/puestos/{puesto_id}/{clave}',response_model=s.ConfigOut,tags=['Configuración'])
def put_position(puesto_id:int,clave:s.Key,data:s.ConfigIn,db:Session=Db,actor:User=CONFIG_WRITE):
    config_position(db,actor,puesto_id)
    if db.get(BaseConfig,clave) is None:raise NotFound('Configuración no encontrada.')
    row=db.get(PositionConfig,(actor.tenant_id,puesto_id,clave))
    if row is None:db.add(PositionConfig(tenant_id=actor.tenant_id,puesto_id=puesto_id,clave=clave,valor=data.valor))
    else:row.valor=data.valor
    svc.commit(db);return configuration.effective(db,actor.tenant_id,clave,puesto_id)

@router.get('/configuracion/efectiva/{clave}',response_model=s.ConfigOut,tags=['Configuración'])
def effective(clave:s.Key,puesto_id:int|None=Query(default=None,gt=0),db:Session=Db,actor:User=CONFIG_READ):
    if puesto_id is not None:config_position(db,actor,puesto_id)
    return configuration.effective(db,actor.tenant_id,clave,puesto_id)

@router.post('/consentimientos',status_code=201,response_model=s.ConsentOut,tags=['Consentimientos'])
def consent(data:s.ConsentIn,db:Session=Db,actor:User=CONSENT):
    row=Consent(tenant_id=actor.tenant_id,user_id=actor.id,**data.model_dump());db.add(row);svc.commit(db);return row

@router.get('/consentimientos',response_model=Page[s.ConsentOut],tags=['Consentimientos'])
def consents(page:PageParams=Depends(),db:Session=Db,actor:User=CONSENT):
    return paginate(db,select(Consent).where(Consent.tenant_id==actor.tenant_id,Consent.user_id==actor.id).order_by(Consent.fecha.desc(),Consent.id),page)

@router.get('/org/auditoria',response_model=Page[s.AuditOut],tags=['Auditoría'])
def history(usuario:str|None=None,entidad:Literal['area','puesto','organigrama']|None=None,
            accion:Literal['crear','editar','eliminar','validar','importar']|None=None,desde:date|None=None,hasta:date|None=None,
            page:PageParams=Depends(),db:Session=Db,actor:User=AUDIT):
    stmt=select(Audit).where(Audit.tenant_id==actor.tenant_id, Audit.entidad.in_(('area','puesto','organigrama')))
    if actor.rol=='gerente_unidad':
        if actor.unidad_id is None:raise HTTPException(403,'No tienes una unidad asignada.')
        stmt=stmt.where(Audit.unidad_id==actor.unidad_id)
    if usuario:
        term=usuario.strip()
        stmt=stmt.where(or_(Audit.usuario_nombre.contains(term,autoescape=True),func.lower(Audit.usuario_nombre).contains(term.lower(),autoescape=True)))
    if entidad:stmt=stmt.where(Audit.entidad==entidad)
    if accion:stmt=stmt.where(Audit.accion==accion)
    if desde and hasta and desde>hasta:raise BusinessRule('Desde no puede ser posterior a hasta.')
    if desde:stmt=stmt.where(Audit.fecha>=datetime.combine(desde,time.min,timezone.utc))
    if hasta:stmt=stmt.where(Audit.fecha<=datetime.combine(hasta,time.max,timezone.utc))
    out=paginate(db,stmt.order_by(Audit.fecha.desc(),Audit.id.desc()),page)
    out['items']=[{'id':a.id,'fecha':a.fecha,'usuario':{'id':a.user_id,'nombre':a.usuario_nombre},'accion':a.accion,
        'entidad':a.entidad,'entidad_id':a.entidad_id,'entidad_nombre':a.entidad_nombre,'campo':a.campo,
        'valor_anterior':a.valor_anterior,'valor_nuevo':a.valor_nuevo,'unidad_id':a.unidad_id} for a in out['items']]
    return out

@router.get('/org/organigrama/estado',response_model=s.ValidationOut,tags=['Validación'])
def org_status(unidad_id:int=Query(gt=0),db:Session=Db,actor:User=ORG):return audit.status_for(db,actor,unidad_id)

@router.post('/org/organigrama/validar',response_model=s.ValidationOut,tags=['Validación'])
def validate(data:s.ValidateIn,db:Session=Db,actor:User=VALIDATE):return audit.validate(db,actor,data)
