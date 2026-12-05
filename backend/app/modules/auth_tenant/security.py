"""JWT con separación access/refresh y sesión revocable persistida en SQL."""
import hashlib
import secrets
import uuid
from datetime import datetime, timedelta, timezone
import jwt
from argon2 import PasswordHasher
from argon2.exceptions import VerifyMismatchError, VerificationError, InvalidHashError
from fastapi import Depends, HTTPException, Request
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select, update
from sqlalchemy.orm import Session
from app.core.config import settings
from app.core.db import get_db, utcnow
from app.modules.auth_tenant.models import AuthSession, License, Tenant, User
from app.modules.auth_tenant.rbac import has_permission

HASHER = PasswordHasher()
DUMMY_HASH = HASHER.hash(secrets.token_urlsafe(32))
bearer = HTTPBearer(auto_error=False, scheme_name='BearerJWT', bearerFormat='JWT')

def hash_password(password):
    return HASHER.hash(password)

def check_password(password, hashed):
    try:
        return HASHER.verify(hashed or DUMMY_HASH, password) and bool(hashed)
    except (VerifyMismatchError, VerificationError, InvalidHashError):
        return False

def digest(value):
    return hashlib.sha256(value.encode()).hexdigest()

def as_utc(value):
    return value.replace(tzinfo=timezone.utc) if value.tzinfo is None else value.astimezone(timezone.utc)

def unauthorized(message='Tu sesión venció. Inicia sesión nuevamente.'):
    return HTTPException(401,message,headers={'WWW-Authenticate':'Bearer'})

def secret():
    if len(settings.jwt_secret.encode()) < 32:
        raise HTTPException(503,'Configure JWT_SECRET con al menos 32 bytes aleatorios.')
    return settings.jwt_secret

def encode_token(user, session, kind, expires):
    now = utcnow()
    return jwt.encode({'sub':str(user.id),'user_id':str(user.id),'tenant_id':str(user.tenant_id),
        'rol':user.rol,'sid':str(session.id),'gen':session.generation,'typ':kind,'jti':str(uuid.uuid4()),
        'iat':now,'exp':expires,'iss':settings.jwt_issuer,'aud':settings.jwt_audience},secret(),algorithm='HS256')

def decode_token(token, kind):
    try:
        c=jwt.decode(token,secret(),algorithms=['HS256'],issuer=settings.jwt_issuer,audience=settings.jwt_audience,
            options={'require':['sub','user_id','tenant_id','rol','sid','gen','typ','jti','iat','exp','iss','aud']})
        if c['typ'] != kind or c['sub'] != c['user_id'] or type(c['gen']) is not int:
            raise ValueError('tipo')
        for k in ('sid','user_id','tenant_id','jti'):
            c[k]=uuid.UUID(c[k])
        return c
    except (jwt.InvalidTokenError, ValueError, TypeError, KeyError):
        raise unauthorized() from None

def tenant_lock(db, tenant_id):
    return db.scalar(select(Tenant).where(Tenant.id==tenant_id).with_for_update().execution_options(populate_existing=True))

def usable(db, user, tenant, login=False):
    if not user or not user.activo or not user.password_hash:
        if login:
            raise HTTPException(403,'Usuario desactivado o pendiente de activación. Contacta al administrador.')
        raise unauthorized()
    if not tenant or not tenant.activa:
        raise HTTPException(403,'Empresa suspendida. Contacta al administrador.')
    if user.rol=='superadmin':
        if not tenant.interna:
            raise unauthorized()
        return
    if tenant.interna:
        raise unauthorized()
    license=db.get(License,tenant.id)
    today=utcnow().date()
    if not license or not license.inicio <= today <= license.fin:
        raise HTTPException(403,'Licencia no vigente. Contacta al administrador.')

def session_for(db, c, lock=False):
    stmt=select(AuthSession).where(AuthSession.id==c['sid'],AuthSession.tenant_id==c['tenant_id'],AuthSession.user_id==c['user_id'])
    if lock:
        stmt=stmt.with_for_update()
    sess=db.scalar(stmt.execution_options(populate_existing=True))
    if not sess or sess.revoked_at or as_utc(sess.expires_at)<=utcnow() or sess.generation != c['gen']:
        raise unauthorized()
    return sess

def get_current_user(request:Request, credentials:HTTPAuthorizationCredentials|None=Depends(bearer), db:Session=Depends(get_db)) -> User:
    if not credentials:
        raise unauthorized()
    c=getattr(request.state,'jwt_claims',None) or decode_token(credentials.credentials,'access')
    # Serializa escrituras por empresa en PostgreSQL; una revocación no compite con una escritura autorizada.
    tenant=tenant_lock(db,c['tenant_id']) if request.method not in {'GET','HEAD','OPTIONS'} else db.get(Tenant,c['tenant_id'])
    session_for(db,c)
    user=db.scalar(select(User).where(User.id==c['user_id'],User.tenant_id==c['tenant_id']))
    usable(db,user,tenant)
    if user.rol != c['rol']:
        raise unauthorized()
    if user.rol != "superadmin":
        db.info["tenant_scope"] = user.tenant_id
    request.state.user_id=user.id
    request.state.tenant_id=user.tenant_id
    return user

def require(permission):
    def dependency(user:User=Depends(get_current_user),db:Session=Depends(get_db)):
        if not has_permission(db,user.rol,permission):
            raise HTTPException(403,'No tienes permiso para esta operación.')
        return user
    return dependency

def revoke_user(db, user):
    db.execute(update(AuthSession).where(AuthSession.tenant_id==user.tenant_id,AuthSession.user_id==user.id,
        AuthSession.revoked_at.is_(None)).values(revoked_at=utcnow()))

def issue_pair(db,user,tenant,sess=None):
    now=utcnow()
    if sess is None:
        sess=AuthSession(id=uuid.uuid4(),tenant_id=user.tenant_id,user_id=user.id,refresh_hash='',generation=1,
                         expires_at=now+timedelta(seconds=settings.jwt_refresh_seconds))
        db.add(sess)
    else:
        sess.generation+=1
    access_end=min(now+timedelta(seconds=settings.jwt_access_seconds),as_utc(sess.expires_at))
    if access_end<=now:
        raise unauthorized()
    access=encode_token(user,sess,'access',access_end)
    refresh=encode_token(user,sess,'refresh',as_utc(sess.expires_at))
    sess.refresh_hash=digest(refresh)
    user.ultimo_acceso=now
    db.commit()
    return {'access_token':access,'refresh_token':refresh,'token_type':'bearer','expires_in':max(1,int((access_end-now).total_seconds())),
        'usuario':user,'tenant':{'id':tenant.id,'nombre':tenant.nombre}}
