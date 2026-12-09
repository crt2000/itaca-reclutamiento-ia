"""El tenant y usuario solo se derivan de un JWT validado y una sesión vigente."""
import uuid
from fastapi import Depends, HTTPException, Request
from sqlalchemy import select
from sqlalchemy.orm import Session
from app.modules.org_mof.models import Area
from app.modules.org_mof.service import descendientes
from app.core.db import get_db
from app.modules.auth_tenant.models import User
from app.modules.auth_tenant.rbac import has_permission
from app.modules.auth_tenant.security import get_current_user
from app.modules.auth_tenant import audit


def org_access(request:Request,user:User=Depends(get_current_user),db:Session=Depends(get_db)) -> User:
    path=request.url.path
    method=request.method
    if '/importacion/' in path or path.endswith('/exportacion'):
        perm='org.import'
    else:
        perm='org.read' if method in ('GET','HEAD') else 'org.write'
    if not has_permission(db,user.rol,perm):
        raise HTTPException(403,'No tienes permiso para esta operación.')
    if user.rol=='gerente_unidad':
        a=db.scalar(select(Area).where(Area.tenant_id==user.tenant_id,Area.id==user.unidad_id,Area.tipo=='unidad_negocio',Area.area_padre_id.is_(None),Area.activo.is_(True)))
        if not a:raise HTTPException(403,'No tienes una unidad de negocio válida asignada.')
        padres=dict(db.execute(select(Area.id,Area.area_padre_id).where(Area.tenant_id==user.tenant_id)).all())
        db.info['org_area_scope']=descendientes(padres,a.id)
    if method not in ('GET','HEAD','OPTIONS') and not path.endswith('/vista-previa'):
        if 'org_audit' not in db.info:audit.begin(db,user)
    return user


def get_tenant_id(user:User=Depends(org_access)) -> uuid.UUID:
    return user.tenant_id


def get_user_id(user:User=Depends(get_current_user)) -> str:
    return str(user.id)
