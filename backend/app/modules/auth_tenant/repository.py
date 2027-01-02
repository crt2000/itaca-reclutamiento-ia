from sqlalchemy import func, select
from app.modules.auth_tenant.models import Tenant, User

def user_by_email(db,email):
    return db.scalar(select(User).where(User.email==email))

def tenant_user(db,tenant_id,user_id):
    return db.scalar(select(User).where(User.tenant_id==tenant_id,User.id==user_id))

def active_count(db,tenant_id):
    return db.scalar(select(func.count()).select_from(User).where(User.tenant_id==tenant_id,User.activo.is_(True))) or 0

def admin_count(db,tenant_id):
    return db.scalar(select(func.count()).select_from(User).where(User.tenant_id==tenant_id,User.activo.is_(True),User.rol=='admin_empresa')) or 0
