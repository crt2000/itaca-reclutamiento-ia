import json
from datetime import date,timedelta
from pathlib import Path
from uuid import UUID
import pytest
from sqlalchemy import select
from fastapi import HTTPException
from app.core.db import utcnow
from app.modules.auth_tenant.models import User, Tenant, License, AuthSession, Audit
from app.modules.auth_tenant.redis_store import TenantRedis,tenant_key
from app.modules.auth_tenant.security import encode_token
from app.modules.org_mof.models import Area
from tests.conftest import EMPRESA_A,EMPRESA_B,TEST_PASSWORD

API='/api/v1'

def login(c,email):
    r=c.post(API+'/auth/login',json={'email':email,'password':TEST_PASSWORD});assert r.status_code==200,r.text;return r.json()
def auth(c,email):return {'Authorization':'Bearer '+login(c,email)['access_token']}
def add_user(db,tid,email,role,hashed,unit=None):
    u=User(tenant_id=UUID(tid),email=email,nombre=role,rol=role,password_hash=hashed,unidad_id=unit);db.add(u);db.commit();return u.id

def test_authentication_required_and_header_ignored(client,B,estructura):
    assert client.get(API+'/org/puestos',headers={'Authorization':'','X-Tenant-ID':EMPRESA_A}).status_code==401
    assert client.get(API+'/org/importacion/plantilla',headers={'Authorization':''}).status_code==401
    r=client.get(API+'/org/puestos',headers={**B,'X-Tenant-ID':EMPRESA_A});assert r.status_code==200 and r.json()['total']==0
    assert client.get(API+'/org/puestos/'+str(estructura['ger']['id']),headers=B).status_code==404

def test_bad_credentials_and_jwt(client):
    for email in ['admin-a@example.test','missing@example.test']:
        r=client.post(API+'/auth/login',json={'email':email,'password':'incorrecta'});assert r.status_code==401 and r.json()['error']['mensaje']=='Correo o contraseña incorrectos.'
    pair=login(client,'admin-a@example.test');parts=pair['access_token'].split('.');parts[2]=('A' if parts[2][0]!='A' else 'B')+parts[2][1:]
    for token in ['.'.join(parts),pair['refresh_token']]:assert client.get(API+'/usuarios',headers={'Authorization':'Bearer '+token}).status_code==401

def test_expired_jwt(client,SessionTest):
    pair=login(client,'admin-a@example.test')
    with SessionTest() as db:
        u=db.scalar(select(User).where(User.email=='admin-a@example.test'))
        sess=db.scalar(select(AuthSession).where(AuthSession.user_id==u.id).order_by(AuthSession.created_at.desc()).limit(1))
        token=encode_token(u,sess,'access',utcnow()-timedelta(seconds=30))
    assert client.get(API+'/usuarios',headers={'Authorization':'Bearer '+token}).status_code==401

def test_rotation_logout(client):
    pair=login(client,'admin-a@example.test');old={'refresh_token':pair['refresh_token']}
    new=client.post(API+'/auth/refresh',json=old);assert new.status_code==200,new.text
    assert client.post(API+'/auth/refresh',json=old).status_code==401
    assert client.get(API+'/usuarios',headers={'Authorization':'Bearer '+pair['access_token']}).status_code==401
    pair2=new.json();assert client.post(API+'/auth/logout',json={'refresh_token':pair2['refresh_token']}).status_code==204
    assert client.get(API+'/usuarios',headers={'Authorization':'Bearer '+pair2['access_token']}).status_code==401
    assert client.post(API+'/auth/refresh',json={'refresh_token':pair2['refresh_token']}).status_code==401

def test_superadmin_company_license_invitation(client):
    root=auth(client,'root@example.test')
    assert client.get(API+'/tenants').status_code==403
    r=client.get(API+'/tenants',headers=root);assert r.status_code==200 and r.json()['total']==2,r.text
    payload={'nombre':'Nueva Empresa','ruc':'20999999999'}
    r=client.post(API+'/tenants',headers=root,json=payload);assert r.status_code==201,r.text;tid=r.json()['id']
    assert client.post(API+'/tenants',headers=root,json=payload).status_code==409
    r=client.post(API+f'/tenants/{tid}/administrador',headers=root,json={'nombre':'Admin nuevo','email':'nuevo@example.test'});assert r.status_code==201,r.text
    uid=r.json()['administrador']['id'];inv=json.loads(Path(f'.local_invitations/{uid}.json').read_text())
    assert client.post(API+'/auth/activar',json={'token':inv['token'],'password':TEST_PASSWORD}).status_code==204
    assert client.post(API+'/auth/activar',json={'token':inv['token'],'password':TEST_PASSWORD}).status_code==401
    assert client.post(API+'/auth/login',json={'email':'nuevo@example.test','password':TEST_PASSWORD}).status_code==403
    today=date.today();lic={'plan':'basico','max_usuarios':1,'inicio':str(today-timedelta(days=1)),'fin':str(today+timedelta(days=30))}
    r=client.put(API+f'/tenants/{tid}/licencia',headers=root,json=lic);assert r.status_code==200,r.text
    h=auth(client,'nuevo@example.test');assert client.post(API+'/usuarios',headers=h,json={'nombre':'X','email':'x@example.test','rol':'analista_gdh'}).status_code==409

def test_admin_no_self_escalation_or_cross_tenant(client,B):
    a=login(client,'admin-a@example.test')['usuario'];b=login(client,'admin-b@example.test')['usuario']
    assert client.get(API+'/usuarios',headers=B).json()['total']==1
    assert client.patch(API+'/usuarios/'+b['id'],json={'activo':False}).status_code==404
    assert client.patch(API+'/usuarios/'+a['id'],json={'rol':'postulante'}).status_code==422
    assert client.post(API+'/usuarios',json={'nombre':'X','email':'x@example.test','rol':'superadmin'}).status_code==403

def test_revoke_user_and_last_admin(client,SessionTest,password_hash):
    with SessionTest() as db:
        uid=add_user(db,EMPRESA_A,'second@example.test','admin_empresa',password_hash)
    pair=login(client,'second@example.test');h={'Authorization':'Bearer '+pair['access_token']}
    a=login(client,'admin-a@example.test')['usuario']
    assert client.patch(API+'/usuarios/'+a['id'],headers=h,json={'activo':False}).status_code==200
    assert client.get(API+'/usuarios').status_code==401
    assert client.patch(API+'/usuarios/'+str(uid),headers=h,json={'activo':False}).status_code==422

def test_revoke_other_user_on_disable(client,SessionTest,password_hash):
    with SessionTest() as db:uid=add_user(db,EMPRESA_A,'analista@example.test','analista_gdh',password_hash)
    pair=login(client,'analista@example.test');h={'Authorization':'Bearer '+pair['access_token']}
    assert client.get(API+'/org/areas',headers=h).status_code==200
    assert client.patch(API+'/usuarios/'+str(uid),json={'activo':False}).status_code==200
    assert client.get(API+'/org/areas',headers=h).status_code==401
    assert client.post(API+'/auth/refresh',json={'refresh_token':pair['refresh_token']}).status_code==401

def test_inheritance_and_global_permission(client,B):
    root=auth(client,'root@example.test');base={'valor':{'escala':{'min':1,'max':5},'lista':[1,2]}}
    assert client.put(API+'/configuracion/base/disc',json=base).status_code==403
    r=client.put(API+'/configuracion/base/disc',headers=root,json=base);assert r.status_code==200,r.text
    r=client.put(API+'/configuracion/empresa/disc',json={'valor':{'escala':{'max':10}}});assert r.status_code==200,r.text
    assert r.json()['valor']['escala']=={'min':1,'max':10}
    assert client.get(API+'/configuracion/efectiva/disc',headers=B).json()['valor']['escala']=={'min':1,'max':5}

def test_consent_own(client,SessionTest,password_hash):
    with SessionTest() as db:
        add_user(db,EMPRESA_A,'p@example.test','postulante',password_hash);add_user(db,EMPRESA_B,'p-b@example.test','postulante',password_hash)
    h=auth(client,'p@example.test');other=auth(client,'p-b@example.test')
    data={'finalidad':'Evaluación de postulación','version':'demo-v1','aceptado':True}
    r=client.post(API+'/consentimientos',headers=h,json=data);assert r.status_code==201,r.text
    assert client.get(API+'/consentimientos',headers=h).json()['total']==1
    assert client.get(API+'/consentimientos',headers=other).json()['total']==0
    assert client.get(API+'/org/puestos',headers=h).status_code==403

def test_scope_layer(client,SessionTest):
    with SessionTest() as db:
        db.add(Area(tenant_id=UUID(EMPRESA_B),nombre='Secreta B'));db.commit()
        db.info['tenant_scope']=UUID(EMPRESA_A)
        assert db.scalars(select(Area)).all()==[]
        db.add(Area(tenant_id=UUID(EMPRESA_B),nombre='Intrusa'))
        with pytest.raises(HTTPException):db.commit()
        db.rollback()

def test_namespace_redis():
    class Fake:
        def __init__(self):self.data={}
        def set(self,k,v,ex):self.data[k]=v;return True
        def get(self,k):return self.data.get(k)
        def delete(self,k):return int(self.data.pop(k,None) is not None)
    f=Fake();a=TenantRedis(EMPRESA_A,f);b=TenantRedis(EMPRESA_B,f)
    a.set_json('demo','mismo',{'valor':'A'});b.set_json('demo','mismo',{'valor':'B'})
    assert a.get_json('demo','mismo')=={'valor':'A'} and b.get_json('demo','mismo')=={'valor':'B'}
    assert tenant_key(EMPRESA_A,'demo','mismo').startswith('tenant:'+EMPRESA_A+':')
    a.delete('demo','mismo');assert b.get_json('demo','mismo')=={'valor':'B'}

def test_audit_and_validation(client,estructura,SessionTest,password_hash,B):
    unit=estructura['mkt']['id'];pid=estructura['ger']['id']
    with SessionTest() as db:
        add_user(db,EMPRESA_A,'gerente@example.test','gerente_unidad',password_hash,unit)
    manager=auth(client,'gerente@example.test')
    other_unit=client.post(API+'/org/areas',json={'nombre':'Otra unidad','tipo':'unidad_negocio'}).json()['id']
    assert client.get(API+'/org/areas/'+str(other_unit),headers=manager).status_code==404
    assert client.get(API+'/org/areas',headers=manager).json()['total']==2
    status=client.get(API+'/org/organigrama/estado',params={'unidad_id':unit},headers=manager).json()
    payload={'unidad_id':unit,'revision':status['revision']}
    assert client.post(API+'/org/organigrama/validar',json=payload).status_code==403
    assert client.post(API+'/org/organigrama/validar',headers=manager,json={'unidad_id':other_unit,'revision':1}).status_code==404
    r=client.post(API+'/org/organigrama/validar',headers=manager,json=payload);assert r.status_code==200,r.text;assert r.json()['estado']=='validado' and r.json()['validado_en']
    assert client.patch(API+'/org/puestos/'+str(pid),json={'nombre':'Gerente modificado'}).status_code==200
    state=client.get(API+'/org/organigrama/estado',params={'unidad_id':unit},headers=manager).json();assert state['estado']=='borrador' and state['revision']>status['revision']
    assert client.post(API+'/org/organigrama/validar',headers=manager,json=payload).status_code==409
    history=client.get(API+'/org/auditoria',params={'entidad':'puesto','accion':'editar','usuario':'Empresa A'}).json()
    assert any(i['campo']=='nombre' and i['valor_anterior']=='Gerente de Marketing' and i['valor_nuevo']=='Gerente modificado' for i in history['items'])
    assert client.get(API+'/org/auditoria',headers=B).json()['total']==0
    assert client.get(API+'/org/organigrama/estado',params={'unidad_id':unit},headers=B).status_code==404
    assert client.get(API+'/org/auditoria',params={'entidad':'organigrama','accion':'validar'}).json()['total']==1
    # Fallo de negocio no debe registrar un cambio.
    n=client.get(API+'/org/auditoria').json()['total']
    assert client.patch(API+'/org/puestos/'+str(pid),json={'area_id':99999}).status_code==422
    assert client.get(API+'/org/auditoria').json()['total']==n

def test_position_inheritance(client,estructura,B):
    root=auth(client,'root@example.test');pid=estructura['ger']['id']
    assert client.put(API+'/configuracion/base/disc',headers=root,json={'valor':{'escala':{'min':1,'max':5},'D':2}}).status_code==200
    assert client.put(API+'/configuracion/empresa/disc',json={'valor':{'escala':{'max':10}}}).status_code==200
    r=client.put(API+f'/configuracion/puestos/{pid}/disc',json={'valor':{'D':8}});assert r.status_code==200,r.text
    assert r.json()['valor']=={'escala':{'min':1,'max':10},'D':8}
    assert client.get(API+'/configuracion/efectiva/disc',params={'puesto_id':pid},headers=B).status_code==404
    assert client.get(API+'/configuracion/efectiva/disc',params={'puesto_id':pid}).json()['valor']['D']==8

def test_audit_import_and_delete(client,estructura):
    from tests.test_import_export import _csv
    r=client.post(API+'/org/importacion/vista-previa',files={'archivo':('demo.csv',_csv([{'codigo_puesto':'AUD-1','puesto':'Temporal','area':'Diseño','reporta_a':'MKT-001'}]),'text/csv')});assert r.status_code==201,r.text
    assert client.post(API+'/org/importacion/'+r.json()['id']+'/confirmar').status_code==200
    assert client.get(API+'/org/auditoria',params={'accion':'importar'}).json()['total']==1
    p=client.get(API+'/org/puestos',params={'q':'AUD-1'}).json()['items'][0]
    assert client.delete(API+'/org/puestos/'+str(p['id'])).status_code==204
    rows=client.get(API+'/org/auditoria',params={'accion':'eliminar','entidad':'puesto'}).json()['items']
    assert any(r['entidad_id']==str(p['id']) and r['valor_anterior'] and r['valor_nuevo'] is None for r in rows)
