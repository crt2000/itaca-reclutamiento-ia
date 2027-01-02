"""Pruebas S6-N1. HTTP real de FastAPI con DB SQLite aislada por fixture."""
from datetime import timedelta
from uuid import UUID, uuid4

import pytest
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError
from app.modules.auth_tenant.models import User, Audit
from app.modules.recruitment.models import Requerimiento
from app.modules.recruitment.service import hoy
from tests.conftest import EMPRESA_A, EMPRESA_B, TEST_PASSWORD

API = '/api/v1'
REQ = API + '/requerimientos'


def login(client, email):
    r = client.post(API + '/auth/login', json={'email': email, 'password': TEST_PASSWORD})
    assert r.status_code == 200, r.text
    return {'Authorization': 'Bearer ' + r.json()['access_token']}


def valid(client, actor, unit):
    r = client.get(API + '/org/organigrama/estado', headers=actor, params={'unidad_id': unit})
    assert r.status_code == 200, r.text
    r = client.post(API + '/org/organigrama/validar', headers=actor, json={'unidad_id': unit, 'revision': r.json()['revision']})
    assert r.status_code == 200, r.text


@pytest.fixture
def ctx(client, estructura, SessionTest, password_hash, B):
    unit = estructura['mkt']['id']
    pid = estructura['disenador']['id']
    other = client.post(API+'/org/areas', json={'nombre': 'Otra unidad', 'tipo': 'unidad_negocio'}).json()['id']
    other_pid = client.post(API+'/org/puestos', json={'nombre': 'Otro puesto', 'area_id': other, 'mof': {'funciones_principales': ['Ejemplo']}}).json()['id']
    bunit = client.post(API+'/org/areas', headers=B, json={'nombre': 'Unidad B', 'tipo': 'unidad_negocio'}).json()['id']
    bpid = client.post(API+'/org/puestos', headers=B, json={'nombre': 'Puesto B', 'area_id': bunit, 'mof': {'funciones_principales': ['Ejemplo B']}}).json()['id']
    accounts = [('ger-a', EMPRESA_A, 'gerente_unidad', unit), ('ger-a2', EMPRESA_A, 'gerente_unidad', unit),
                ('ger-other', EMPRESA_A, 'gerente_unidad', other), ('gdh-a', EMPRESA_A, 'analista_gdh', None),
                ('ger-b', EMPRESA_B, 'gerente_unidad', bunit), ('gdh-b', EMPRESA_B, 'analista_gdh', None),
                ('post-a', EMPRESA_A, 'postulante', None)]
    with SessionTest() as db:
        for name, tenant, role, u in accounts:
            db.add(User(tenant_id=UUID(tenant), nombre=name, email=name+'@example.test', rol=role, unidad_id=u, password_hash=password_hash))
        db.commit()
    headers = {name: login(client, name+'@example.test') for name, *_ in accounts}
    return dict(unit=unit, pid=pid, other=other, other_pid=other_pid, bunit=bunit, bpid=bpid, headers=headers, no_mof=estructura['ger']['id'])


def body(pid, **kwargs):
    return dict(puesto_id=pid, motivo='Necesidad de personal en la unidad.', cantidad=2, fecha_requerida=str(hoy()+timedelta(days=30)), perfil_version=1, **kwargs)


def create(client, ctx):
    manager = ctx['headers']['ger-a']
    valid(client, manager, ctx['unit'])
    r = client.post(REQ, headers=manager, json=body(ctx['pid']))
    assert r.status_code == 201, r.text
    return r.json()


def test_req_flow_audit_and_pagination(client, ctx):
    h=ctx['headers']; manager=h['ger-a']; gdh=h['gdh-a']; req=create(client,ctx); path=REQ+'/'+req['id']
    assert UUID(req['id']) and req['estado']=='borrador' and req['perfil_version']==1
    assert req['perfil_snapshot']['mof']['funciones_principales']==['Diseñar flyers']
    assert req['perfil_desactualizado'] is False and req['tenant_id']==EMPRESA_A
    assert client.get(REQ,headers=gdh).json()['total']==0
    assert client.get(path,headers=gdh).status_code==404
    assert client.get(REQ,headers=manager,params={'mias':True,'size':1}).json()['items'][0]['id']==req['id']
    assert client.post(path+'/enviar',headers=manager).json()['estado']=='enviada'
    assert client.get(REQ,headers=gdh,params={'estado':'enviada'}).json()['total']==1
    assert client.post(path+'/enviar',headers=manager).status_code==409
    assert client.post(path+'/observar',headers=gdh,json={'comentario_gdh':'   '}).status_code==422
    assert client.post(path+'/observar',headers=gdh,json={'comentario_gdh':'Precisar contratación temporal'}).json()['estado']=='observada'
    assert client.patch(path,headers=manager,json={'motivo':'Contrato temporal por tres meses.'}).status_code==200
    assert client.post(path+'/enviar',headers=manager).json()['estado']=='enviada'
    approved=client.post(path+'/aprobar',headers=gdh).json()
    assert approved['estado']=='aprobada' and approved['revisado_por'] and approved['revisado_en']
    assert client.post(path+'/aprobar',headers=gdh).status_code==409
    assert client.patch(path,headers=manager,json={'cantidad':1}).status_code==409
    hist=client.get(path+'/historial',headers=gdh,params={'size':100}).json()['items']
    transitions={(x['valor_anterior'],x['valor_nuevo']) for x in hist if x['campo']=='estado'}
    assert {(None,'borrador'),('borrador','enviada'),('enviada','observada'),('observada','enviada'),('enviada','aprobada')} <= transitions
    assert any(x['campo']=='motivo' and x['valor_nuevo']=='Contrato temporal por tres meses.' for x in hist)
    assert any(x['campo']=='estado' and x['valor_nuevo']=='aprobada' and x['usuario']['nombre']=='gdh-a' for x in hist)
    assert all(x['entidad']!='requerimiento' for x in client.get(API+'/org/auditoria',params={'size':100}).json()['items'])


def test_req_scope_rbac_and_spoof(client,ctx):
    h=ctx['headers']; req=create(client,ctx); path=REQ+'/'+req['id']
    for actor in ['ger-a2','ger-other','ger-b','gdh-b']:
        assert client.get(path,headers=h[actor]).status_code==404
        assert client.get(path+'/historial',headers=h[actor]).status_code==404
        assert client.get(REQ,headers=h[actor]).json()['total']==0
    for actor in ['ger-a2','ger-other','ger-b']:
        assert client.patch(path,headers=h[actor],json={'cantidad':3}).status_code==404
        assert client.post(path+'/enviar',headers=h[actor]).status_code==404
    assert client.post(path+'/aprobar',headers=h['gdh-b']).status_code==404
    assert client.post(path+'/observar',headers=h['ger-a'],json={'comentario_gdh':'No autorizado'}).status_code==403
    assert client.post(path+'/aprobar',headers=h['ger-a']).status_code==403
    assert client.post(REQ,headers=h['gdh-a'],json=body(ctx['pid'])).status_code==403
    assert client.post(REQ,json=body(ctx['pid'])).status_code==403  # admin
    assert client.get(REQ,headers=h['post-a']).status_code==403
    assert client.get(REQ,headers={'Authorization':''}).status_code==401
    assert client.post(REQ,headers=h['ger-a'],json=body(ctx['other_pid'])).status_code==404
    assert client.post(REQ,headers={**h['ger-a'],'X-Tenant-ID':EMPRESA_B},json=body(ctx['bpid'])).status_code==404
    assert client.post(REQ,headers=h['ger-a'],json={**body(ctx['pid']),'tenant_id':EMPRESA_B}).status_code==422
    assert client.post(REQ,headers=h['ger-a'],json={**body(ctx['pid']),'estado':'aprobada'}).status_code==422
    assert client.post(path+'/enviar',headers=h['ger-a']).status_code==200
    assert client.get(path,headers=h['gdh-b']).status_code==404
    valid(client,h['ger-b'],ctx['bunit'])
    b=client.post(REQ,headers=h['ger-b'],json=body(ctx['bpid'])); assert b.status_code==201,b.text
    assert b.json()['tenant_id']==EMPRESA_B and client.get(REQ,headers=h['ger-a']).json()['total']==1


def test_req_active_validated_mof_and_version(client,ctx):
    h=ctx['headers']['ger-a']; pid=ctx['pid']; p=body(pid)
    assert client.post(REQ,headers=h,json=p).status_code==409
    valid(client,h,ctx['unit'])
    assert client.post(REQ,headers=h,json=body(ctx['no_mof'])).status_code==422
    assert client.post(REQ,headers=h,json={**p,'perfil_version':99}).status_code==409
    assert client.patch(API+'/org/puestos/'+str(pid),json={'estado':'inactivo'}).status_code==200
    valid(client,h,ctx['unit'])
    assert client.post(REQ,headers=h,json=p).status_code==422
    assert client.patch(API+'/org/puestos/'+str(pid),json={'estado':'activo'}).status_code==200
    valid(client,h,ctx['unit'])
    req=client.post(REQ,headers=h,json=p).json(); path=REQ+'/'+req['id']
    assert client.put(API+'/org/puestos/'+str(pid)+'/mof',json={'funciones_principales':['Nuevo perfil']}).status_code==200
    stale=client.get(path,headers=h).json()
    assert stale['perfil_desactualizado'] and stale['perfil_version']==1 and stale['perfil_actual_version']==2
    assert stale['perfil_snapshot']['mof']['funciones_principales']==['Diseñar flyers']
    assert client.post(path+'/enviar',headers=h).status_code==409
    valid(client,h,ctx['unit'])
    assert client.post(path+'/enviar',headers=h).status_code==409
    updated=client.patch(path,headers=h,json={'perfil_version':2}).json(); assert updated['perfil_version']==2 and not updated['perfil_desactualizado']
    assert client.post(path+'/enviar',headers=h).status_code==200
    assert client.patch(API+'/org/puestos/'+str(pid),json={'nombre':'Nuevo nombre'}).status_code==200
    gdh=ctx['headers']['gdh-a']
    assert client.get(path,headers=gdh).json()['perfil_desactualizado'] is True
    assert client.post(path+'/aprobar',headers=gdh).json()['perfil_desactualizado'] is True


def test_req_inputs_and_cancel(client,ctx):
    h=ctx['headers']['ger-a']; valid(client,h,ctx['unit']); p=body(ctx['pid'])
    for invalid in [{'cantidad':0},{'cantidad':51},{'cantidad':True},{'motivo':'corto'},{'motivo':'x'*1001},{'fecha_requerida':str(hoy()-timedelta(days=1))},{'puesto_id':0}]:
        assert client.post(REQ,headers=h,json={**p,**invalid}).status_code==422
    req=client.post(REQ,headers=h,json=p).json(); path=REQ+'/'+req['id']
    assert client.patch(path,headers=h,json={}).status_code==422
    assert client.patch(path,headers=h,json={'cantidad':None}).status_code==422
    assert client.post(path+'/cancelar',headers=h).json()['estado']=='cancelada'
    assert client.post(path+'/enviar',headers=h).status_code==409
    assert client.get(path,headers=ctx['headers']['gdh-a']).status_code==404
    req=client.post(REQ,headers=h,json=p).json(); path=REQ+'/'+req['id']
    assert client.post(path+'/enviar',headers=h).status_code==200
    assert client.post(path+'/cancelar',headers=h).json()['estado']=='cancelada'
    assert client.get(path,headers=ctx['headers']['gdh-a']).json()['estado']=='cancelada'


def test_req_db_composite_fk_and_constraints(client,ctx,SessionTest):
    req=create(client,ctx)
    with SessionTest() as db:
        row=db.get(Requerimiento,UUID(req['id'])); row.puesto_id=ctx['bpid']
        with pytest.raises(IntegrityError): db.commit()
        db.rollback()
        row=db.get(Requerimiento,UUID(req['id'])); row.cantidad=0
        with pytest.raises(IntegrityError): db.commit()
        db.rollback()
        row=db.get(Requerimiento,UUID(req['id'])); row.estado='observada'; row.comentario_gdh=None
        with pytest.raises(IntegrityError): db.commit()
        db.rollback()
        assert db.scalar(select(Audit).where(Audit.entidad=='requerimiento',Audit.entidad_id==req['id'])) is not None
