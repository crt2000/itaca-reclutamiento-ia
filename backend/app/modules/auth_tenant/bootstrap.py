"""Inicialización explícita. Demo solo con DEMO_MODE=true; nunca contraseñas fijas."""
import argparse
import getpass
import json
import secrets
import uuid
from datetime import timedelta
from pathlib import Path
from sqlalchemy import select
from app.core.config import settings
from app.core.db import SessionLocal, utcnow
from app.modules.auth_tenant.models import BaseConfig, License, Tenant, User
from app.modules.auth_tenant.rbac import seed_catalog
from app.modules.auth_tenant.schemas import AdminCreate
from app.modules.auth_tenant.security import hash_password, secret
from app.modules.org_mof.models import Area, Puesto, PuestoMOF
from app.modules.org_mof import service as org_service
from app.modules.org_mof.schemas import AreaCreate, PuestoCreate, MOFIn
from app.seed import sembrar

INTERNAL=uuid.UUID('00000000-0000-4000-8000-000000000001')
DEMO_B=uuid.UUID('22222222-2222-2222-2222-222222222222')
FILE=Path('.local_demo_credentials.json')

def ensure_tenant(db,id,name,internal=False,ruc=None):
    t=db.get(Tenant,id)
    if t is None:
        t=Tenant(id=id,nombre=name,interna=internal,ruc=ruc);db.add(t);db.flush()
    elif t.interna!=internal:
        raise RuntimeError('El identificador de tenant ya existe con otro ámbito.')
    return t

def ensure_user(db,tenant,name,email,role,password,unit=None,active=True):
    user=db.scalar(select(User).where(User.email==email))
    if user is None:
        user=User(tenant_id=tenant.id,nombre=name,email=email,rol=role,activo=active,password_hash=hash_password(password),unidad_id=unit)
        db.add(user);db.flush()
    elif user.tenant_id!=tenant.id or user.rol!=role:
        raise RuntimeError('Correo existente con otra empresa o rol: '+email)
    return user

def demo(db):
    if not settings.demo_mode:raise RuntimeError('Activa DEMO_MODE=true exclusivamente en entorno local.')
    old=json.loads(FILE.read_text(encoding='utf-8')) if FILE.exists() else {}
    if not isinstance(old,dict):raise RuntimeError('Archivo de credenciales inválido.')
    accounts={}
    def account(t,name,email,role,unit=None,active=True):
        user=db.scalar(select(User).where(User.email==email))
        if user is not None and email not in old:
            raise RuntimeError('La cuenta demo ya existe pero falta el archivo de credenciales. No se restablecerá automáticamente: '+email)
        pw=old.get(email,{}).get('password') or secrets.token_urlsafe(24)
        ensure_user(db,t,name,email,role,pw,unit,active)
        accounts[email]={'password':pw,'rol':role,'tenant_id':str(t.id)}
    platform=ensure_tenant(db,INTERNAL,'Plataforma Ítaca',True)
    a=ensure_tenant(db,settings.dev_tenant_id,'Grupo Ítaca (demo)',ruc='20000000001')
    if a.ruc is None:a.ruc='20000000001'
    b=ensure_tenant(db,DEMO_B,'Andina Retail (demo)',ruc='20000000002')
    if b.ruc is None:b.ruc='20000000002'
    today=utcnow().date()
    for t in (a,b):
        if db.get(License,t.id) is None:
            db.add(License(tenant_id=t.id,plan='empresarial',max_usuarios=50,inicio=today-timedelta(days=1),fin=today+timedelta(days=90)))
    db.commit()
    # Preservar el seed ya cargado; no ejecutar --reset.
    print('Organigrama A:',sembrar(db,a.id))
    unit=db.scalar(select(Area).where(Area.tenant_id==a.id,Area.tipo=='unidad_negocio',Area.area_padre_id.is_(None),Area.activo.is_(True)).order_by(Area.id).limit(1))
    if unit is None:raise RuntimeError('La empresa de prueba A requiere una unidad de negocio.')
    # B tiene un gerente y GDH reales para probar integración y aislamiento. No alterar datos previos.
    unit_b=db.scalar(select(Area).where(Area.tenant_id==b.id,Area.tipo=='unidad_negocio',Area.area_padre_id.is_(None),Area.activo.is_(True)).order_by(Area.id).limit(1))
    if unit_b is None:
        area=org_service.crear_area(db,b.id,AreaCreate(nombre='Unidad demo aislamiento B',tipo='unidad_negocio'))
        unit_b=db.get(Area,area.id)
    b_mof=db.scalar(select(Puesto.id).join(PuestoMOF,(PuestoMOF.tenant_id==Puesto.tenant_id)&(PuestoMOF.puesto_id==Puesto.id)).where(Puesto.tenant_id==b.id,Puesto.area_id==unit_b.id,Puesto.estado=='activo').limit(1))
    if b_mof is None:
        code='DEMO-AISL-B' if not db.scalar(select(Puesto.id).where(Puesto.tenant_id==b.id,Puesto.codigo=='DEMO-AISL-B')) else None
        org_service.crear_puesto(db,b.id,PuestoCreate(nombre='Puesto demo exclusivo B',codigo=code,area_id=unit_b.id,mof=MOFIn(funciones_principales=['Función ficticia de prueba B'])))
    account(platform,'Superadmin Ítaca (demo)','superadmin@itaca.test','superadmin')
    account(platform,'Superadmin equipo (demo)','equipo@itaca.test','superadmin')
    account(platform,'Equipo Root Crew (demo)','equipo@rootcrew.test','superadmin')
    account(a,'Administrador Ítaca (demo)','admin@grupoitaca.test','admin_empresa')
    account(b,'Administrador Andina (demo)','admin@andinaretail.test','admin_empresa')
    account(a,'Gerente de unidad (demo)','gerente@grupoitaca.test','gerente_unidad',unit.id)
    account(a,'Analista GDH (demo)','gdh@grupoitaca.test','analista_gdh')
    account(a,'Analista GDH frontend (demo)','analista@grupoitaca.test','analista_gdh')
    account(a,'Cuenta inactiva (demo)','rosa.quispe@grupoitaca.test','analista_gdh',active=False)
    account(b,'Gerente Andina (demo)','gerente@andinaretail.test','gerente_unidad',unit_b.id)
    account(b,'Analista Andina (demo)','analista@andinaretail.test','analista_gdh')
    account(a,'Postulante (demo)','postulante@grupoitaca.test','postulante')
    if db.get(BaseConfig,'disc') is None:
        db.add(BaseConfig(clave='disc',valor={'estado':'ejemplo_no_oficial','escala':{'min':1,'max':5},'dimensiones':['D','I','S','C']},version=1))
    # Guardar localmente antes del commit de usuarios: si falla commit se puede reintentar con las mismas contraseñas.
    temp=FILE.with_suffix('.tmp')
    with temp.open('w',encoding='utf-8') as f:json.dump(accounts,f,indent=2,ensure_ascii=False)
    try:temp.chmod(0o600)
    except OSError:pass
    temp.replace(FILE)
    db.commit()
    print('Cuentas demo preparadas. Credenciales SOLO en',FILE.resolve())

def production(db):
    if settings.demo_mode:raise RuntimeError('Desactiva DEMO_MODE antes de crear cuentas reales.')
    t=ensure_tenant(db,INTERNAL,'Plataforma Ítaca',True)
    for label in ('Ítaca','Equipo autorizado'):
        data=AdminCreate(nombre=input(f'Nombre del Superadmin {label}: '),email=input('Correo institucional: '))
        pw=getpass.getpass('Contraseña (mínimo 12 caracteres): ')
        if not 12<=len(pw)<=128 or pw!=getpass.getpass('Repite contraseña: '):raise RuntimeError('Contraseña inválida o no coincide.')
        if db.scalar(select(User).where(User.email==data.email)):raise RuntimeError('El correo ya existe. No se restablecerá.')
        ensure_user(db,t,data.nombre,data.email,'superadmin',pw)
    db.commit();print('Cuentas Superadmin iniciales creadas.')

def main():
    parser=argparse.ArgumentParser();g=parser.add_mutually_exclusive_group(required=True);g.add_argument('--demo',action='store_true');g.add_argument('--production',action='store_true');args=parser.parse_args()
    secret()
    with SessionLocal() as db:
        seed_catalog(db);db.commit()
        demo(db) if args.demo else production(db)

if __name__=='__main__':main()
