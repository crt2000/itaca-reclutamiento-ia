import hmac
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from fastapi import HTTPException
from app.core.db import utcnow
from app.core.errors import BusinessRule, Conflict, NotFound
from app.modules.org_mof.models import Area
from app.modules.auth_tenant import repository as repo, security as sec
from app.modules.auth_tenant.invitations import invite
from app.modules.auth_tenant.models import AuthSession, Invitation, License, Tenant, User

def commit(db):
    try:
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise Conflict('El registro entra en conflicto con otro existente.') from exc

def login(db,data):
    user=repo.user_by_email(db,data.email)
    if not sec.check_password(data.password,user.password_hash if user else None):
        raise sec.unauthorized('Correo o contraseña incorrectos.')
    tenant=sec.tenant_lock(db,user.tenant_id)
    # Releer bajo bloqueo para evitar que cambios de cuenta/contraseña durante login sean ignorados.
    db.refresh(user)
    if not sec.check_password(data.password,user.password_hash):
        raise sec.unauthorized('Correo o contraseña incorrectos.')
    sec.usable(db,user,tenant,login=True)
    return sec.issue_pair(db,user,tenant)

def refresh(db,token):
    c=sec.decode_token(token,'refresh')
    tenant=sec.tenant_lock(db,c['tenant_id'])
    sess=sec.session_for(db,c,lock=True)
    if not hmac.compare_digest(sess.refresh_hash,sec.digest(token)):
        raise sec.unauthorized()
    user=repo.tenant_user(db,c['tenant_id'],c['user_id'])
    sec.usable(db,user,tenant)
    if user.rol!=c['rol']:
        raise sec.unauthorized()
    return sec.issue_pair(db,user,tenant,sess)

def logout(db,token):
    c=sec.decode_token(token,'refresh')
    sec.tenant_lock(db,c['tenant_id'])
    sess=sec.session_for(db,c,lock=True)
    if not hmac.compare_digest(sess.refresh_hash,sec.digest(token)):
        raise sec.unauthorized()
    sess.revoked_at=utcnow()
    commit(db)

def activate(db,data):
    key=sec.digest(data.token)
    initial=db.get(Invitation,key)
    if not initial:
        raise sec.unauthorized('Invitación inválida o vencida.')
    tenant=sec.tenant_lock(db,initial.tenant_id)
    inv=db.scalar(select(Invitation).where(Invitation.token_hash==key,Invitation.tenant_id==initial.tenant_id).with_for_update().execution_options(populate_existing=True))
    if not inv or inv.used_at or sec.as_utc(inv.expires_at)<=utcnow():
        raise sec.unauthorized('Invitación inválida o vencida.')
    user=repo.tenant_user(db,inv.tenant_id,inv.user_id)
    if not user or not user.activo or not tenant or not tenant.activa:
        raise sec.unauthorized('Invitación inválida o vencida.')
    user.password_hash=sec.hash_password(data.password)
    inv.used_at=utcnow()
    sec.revoke_user(db,user)
    commit(db)

def get_tenant(db,id,lock=False):
    t=sec.tenant_lock(db,id) if lock else db.get(Tenant,id)
    if not t or t.interna:
        raise NotFound('Empresa no encontrada.')
    return t

def tenant_out(db,t):
    adm=db.scalar(select(User).where(User.tenant_id==t.id,User.rol=='admin_empresa',User.activo.is_(True)).order_by(User.created_at,User.id).limit(1))
    lic=db.get(License,t.id)
    return {'id':t.id,'nombre':t.nombre,'ruc':t.ruc,'activa':t.activa,'created_at':t.created_at,
            'administrador':{'id':adm.id,'nombre':adm.nombre,'email':adm.email} if adm else None,
            'licencia':{k:getattr(lic,k) for k in ('plan','max_usuarios','inicio','fin')} if lic else None,
            'usuarios_activos':repo.active_count(db,t.id)}

def create_tenant(db,data):
    if db.scalar(select(Tenant.id).where(Tenant.ruc==data.ruc)):
        raise Conflict('El RUC ya está registrado.')
    t=Tenant(**data.model_dump());db.add(t);commit(db);return tenant_out(db,t)

def capacity(db,tenant_id,allow_no_license=False):
    lic=db.get(License,tenant_id)
    if not lic:
        if allow_no_license and repo.active_count(db,tenant_id)==0:
            return
        raise Conflict('La empresa necesita una licencia.')
    if repo.active_count(db,tenant_id)>=lic.max_usuarios:
        raise Conflict('Se alcanzó el límite de usuarios de la licencia.')

def set_license(db,tenant_id,data):
    t=get_tenant(db,tenant_id,True)
    if data.max_usuarios<repo.active_count(db,t.id):
        raise BusinessRule('El límite no puede ser menor que los usuarios activos.')
    lic=db.get(License,t.id)
    if not lic:
        lic=License(tenant_id=t.id,**data.model_dump());db.add(lic)
    else:
        for k,v in data.model_dump().items():setattr(lic,k,v)
    commit(db);return tenant_out(db,t)

def check_unit(db,tid,role,unit):
    if role!='gerente_unidad':
        if unit is not None:raise BusinessRule('Solo un gerente tiene unidad asignada.')
        return
    # Puede invitarse antes de asignar unidad; no puede validar hasta tener una válida.
    if unit is None:return
    a=db.scalar(select(Area).where(Area.tenant_id==tid,Area.id==unit,Area.tipo=='unidad_negocio',Area.area_padre_id.is_(None),Area.activo.is_(True)))
    if not a:raise BusinessRule('La unidad no existe o no pertenece a la empresa.')

def new_user(db,tenant_id,data,role,allow_no_license=False):
    if role=='superadmin':raise HTTPException(403,'No puedes asignar Superadmin.')
    if repo.user_by_email(db,data.email):raise Conflict('El correo ya está registrado.')
    capacity(db,tenant_id,allow_no_license)
    unit=getattr(data,'unidad_id',None);check_unit(db,tenant_id,role,unit)
    user=User(tenant_id=tenant_id,nombre=data.nombre,email=data.email,rol=role,unidad_id=unit,activo=True)
    db.add(user)
    try:
        db.flush();invite(db,user);commit(db)
    except IntegrityError as exc:
        db.rollback();raise Conflict('El correo ya está registrado.') from exc
    return user

def assign_admin(db,id,data):
    tenant=get_tenant(db,id,True)
    if not tenant.activa:raise HTTPException(403,'Empresa suspendida.')
    new_user(db,id,data,'admin_empresa',allow_no_license=True)
    return tenant_out(db,tenant)

def update_user(db,actor,id,data):
    user=repo.tenant_user(db,actor.tenant_id,id)
    if not user:raise NotFound('Usuario no encontrado.')
    if user.id==actor.id:raise BusinessRule('No puedes cambiar tu propio rol o estado.')
    changes=data.model_dump(exclude_unset=True)
    role=changes.get('rol',user.rol);active=changes.get('activo',user.activo)
    if role=='superadmin':raise HTTPException(403,'No puedes asignar Superadmin.')
    if user.rol=='admin_empresa' and user.activo and (role!='admin_empresa' or not active) and repo.admin_count(db,actor.tenant_id)<=1:
        raise BusinessRule('Debe permanecer al menos un administrador activo.')
    if not user.activo and active:capacity(db,actor.tenant_id)
    unit=changes.get('unidad_id',user.unidad_id if role=='gerente_unidad' else None)
    check_unit(db,actor.tenant_id,role,unit)
    modified=(role,active,unit)!=(user.rol,user.activo,user.unidad_id)
    user.rol,user.activo,user.unidad_id=role,active,unit
    if modified:sec.revoke_user(db,user)
    commit(db);return user
