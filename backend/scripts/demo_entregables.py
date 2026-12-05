"""Evidencia REAL contra Uvicorn local y Redis; no imprime credenciales ni tokens.
Ejecutar solo contra las cuentas y datos DEMO creados por bootstrap --demo.
"""
import argparse
import json
import sys
import uuid
from datetime import datetime,timezone
from pathlib import Path
import httpx

sys.path.insert(0,str(Path(__file__).resolve().parents[1]))
from app.core.config import settings
from app.modules.auth_tenant.redis_store import TenantRedis

BASE='http://127.0.0.1:8000'
API='/api/v1'
OUT=Path('.local_evidencias')


def main():
    parser=argparse.ArgumentParser();parser.add_argument('--sin-redis',action='store_true',help='Solo para diagnóstico HTTP; no cuenta como prueba de Redis.');args=parser.parse_args()
    if not settings.demo_mode:raise SystemExit('Este script solo puede ejecutarse con DEMO_MODE=true.')
    creds=json.loads(Path('.local_demo_credentials.json').read_text(encoding='utf-8'))
    OUT.mkdir(exist_ok=True)
    with httpx.Client(base_url=BASE,timeout=20) as c:
        def call(method,path,status,headers=None,**kwargs):
            r=c.request(method,path,headers=headers,**kwargs)
            if r.status_code!=status:
                raise RuntimeError(f'{method} {path}: se esperaba {status}, se recibió {r.status_code}. Revisa Uvicorn y las cuentas demo.')
            return r.json() if r.content else None
        def login(email):
            pair=call('POST',API+'/auth/login',200,json={'email':email,'password':creds[email]['password']})
            if pair['usuario']['tenant_id']!=creds[email]['tenant_id']:raise RuntimeError('Cuenta demo no corresponde al tenant esperado.')
            return {'Authorization':'Bearer '+pair['access_token']},pair['usuario'],pair['refresh_token']
        call('GET','/health',200)
        ah,au,ar=login('admin@grupoitaca.test');bh,bu,br=login('admin@andinaretail.test');gh,gu,gr=login('gerente@grupoitaca.test')
        assert au['tenant_id']!=bu['tenant_id'] and gu['tenant_id']==au['tenant_id'] and gu['unidad_id']
        print('ENTREGA 1 | Aislamiento real de dos empresas',flush=True)
        print(f'A: {au["tenant_id"]} | B: {bu["tenant_id"]}',flush=True)
        manager_positions=call('GET',API+'/org/puestos',200,gh,params={'size':100})['items']
        if not manager_positions:raise RuntimeError('La unidad del gerente debe contener al menos un puesto demo.')
        p=manager_positions[0];pid=p['id'];name=p['nombre']
        # Dar a B su propio puesto para probar que ve sus datos (no solo un listado vacío).
        positions_b=call('GET',API+'/org/puestos',200,bh,params={'q':'DEMO-AISL-B'})['items']
        if not positions_b:
            area=call('GET',API+'/org/areas',200,bh,params={'q':'Unidad demo aislamiento B'})['items']
            if not area:area=[call('POST',API+'/org/areas',201,bh,json={'nombre':'Unidad demo aislamiento B','tipo':'unidad_negocio'})]
            own_b=call('POST',API+'/org/puestos',201,bh,json={'nombre':'Puesto demo exclusivo B','codigo':'DEMO-AISL-B','area_id':area[0]['id']})
        else:own_b=positions_b[0]
        a_list=call('GET',API+'/org/puestos',200,ah,params={'size':100})
        b_list=call('GET',API+'/org/puestos',200,bh,params={'size':100})
        assert pid in [x['id'] for x in a_list['items']] and own_b['id'] not in [x['id'] for x in a_list['items']]
        assert own_b['id'] in [x['id'] for x in b_list['items']] and pid not in [x['id'] for x in b_list['items']]
        path=API+f'/org/puestos/{pid}'
        call('GET',path,200,ah)
        call('GET',path,404,bh)
        call('PATCH',path,404,bh,json={'nombre':'NO AUTORIZADO'})
        call('DELETE',path,404,bh)
        call('GET',API+f'/org/puestos/{own_b["id"]}',404,ah)
        call('GET',path,404,{**bh,'X-Tenant-ID':au['tenant_id']})
        call('GET',API+'/org/puestos',401,{'X-Tenant-ID':au['tenant_id']})
        assert call('GET',path,200,ah)['nombre']==name
        redis_result='NO EJECUTADO'
        if not args.sin_redis:
            key=uuid.uuid4().hex;a=TenantRedis(au['tenant_id']);b=TenantRedis(bu['tenant_id'])
            try:
                a.set_json('evidencia',key,{'empresa':'A'},ttl=60);b.set_json('evidencia',key,{'empresa':'B'},ttl=60)
                assert a.get_json('evidencia',key)=={'empresa':'A'} and b.get_json('evidencia',key)=={'empresa':'B'}
                a.delete('evidencia',key);assert b.get_json('evidencia',key)=={'empresa':'B'}
                redis_result='OK: misma clave, namespaces y valores independientes.'
            finally:a.delete('evidencia',key);b.delete('evidencia',key)
        isolation={'fecha_utc':datetime.now(timezone.utc).isoformat(),'tenant_a':au['tenant_id'],'tenant_b':bu['tenant_id'],
            'puestos_a':a_list['total'],'puestos_b':b_list['total'],'puesto_a':{'id':pid,'nombre':name},'puesto_b':{'id':own_b['id'],'nombre':own_b['nombre']},
            'A_lee_A':200,'B_lee_B':200,'B_lee_A':404,'B_modifica_A':404,'B_elimina_A':404,'A_lee_B':404,'B_falsifica_X_Tenant_ID':404,'sin_JWT':401,'A_sin_cambios':True,'redis':redis_result}
        print(json.dumps(isolation,indent=2,ensure_ascii=False),flush=True)
        (OUT/'S3_aislamiento.json').write_text(json.dumps(isolation,indent=2,ensure_ascii=False),encoding='utf-8')
        print('\nENTREGA 2 | Auditoría y validación oficial',flush=True)
        unit=gu['unidad_id'];status_path=API+'/org/organigrama/estado';validate_path=API+'/org/organigrama/validar'
        initial=call('GET',status_path,200,gh,params={'unidad_id':unit})
        data={'unidad_id':unit,'revision':initial['revision']}
        call('POST',validate_path,403,ah,json=data)
        validated=call('POST',validate_path,200,gh,json=data);assert validated['estado']=='validado' and validated['validado_por']==gu['id'] and validated['validado_en']
        new_name=(name[:115]+' | demo '+datetime.now(timezone.utc).strftime('%H%M%S')+'-'+uuid.uuid4().hex[:6])[:150]
        updated=call('PATCH',path,200,ah,json={'nombre':new_name});assert updated['nombre']==new_name
        draft=call('GET',status_path,200,gh,params={'unidad_id':unit});assert draft['estado']=='borrador' and draft['revision']>validated['revision']
        call('POST',validate_path,409,gh,json=data)
        rows=call('GET',API+'/org/auditoria',200,ah,params={'entidad':'puesto','accion':'editar','usuario':au['nombre'],'size':100})['items']
        event=next((x for x in rows if x['entidad_id']==str(pid) and x['campo']=='nombre' and x['valor_anterior']==name and x['valor_nuevo']==new_name),None)
        assert event and event['usuario']['id']==au['id']
        status_events=call('GET',API+'/org/auditoria',200,ah,params={'entidad':'organigrama','size':100})['items']
        invalidation=next((x for x in status_events if x['entidad_id']==str(unit) and x['valor_anterior']=='validado' and x['valor_nuevo']=='borrador'),None)
        assert invalidation
        evidence={'fecha_utc':datetime.now(timezone.utc).isoformat(),'unidad_id':unit,'validado':validated,'cambio_puesto':event,'borrador_tras_editar':draft,'evento_invalidacion':invalidation,'admin_no_valida':403,'revision_antigua_rechazada':409}
        print(json.dumps(evidence,indent=2,ensure_ascii=False),flush=True)
        (OUT/'S5_auditoria_validacion.json').write_text(json.dumps(evidence,indent=2,ensure_ascii=False),encoding='utf-8')
        # Restaurar el nombre demo; esta acción también queda en el historial.
        call('PATCH',path,200,ah,json={'nombre':name})
        for token in (ar,br,gr):call('POST',API+'/auth/logout',204,json={'refresh_token':token})
        print('\nEvidencias guardadas en .local_evidencias/ (sin tokens ni contraseñas).',flush=True)
        if args.sin_redis:print('ATENCIÓN: Redis no comprobado; vuelve a ejecutar sin --sin-redis.')

if __name__=='__main__':main()
