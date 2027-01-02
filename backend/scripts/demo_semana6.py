"""Comprobación HTTP real de S6-A2/N1. Solo datos DEMO; no imprime credenciales.
Deja una solicitud aprobada de ejemplo y su historial; no cambia perfiles MOF.
"""
import json
import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

import httpx

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from app.core.config import settings
from app.modules.recruitment.service import hoy

BASE = 'http://127.0.0.1:8000'
API = '/api/v1'
REQ = API + '/requerimientos'
OUT = Path('.local_evidencias')


def main():
    if not settings.demo_mode:
        raise SystemExit('Solo se admite DEMO_MODE=true en desarrollo.')
    creds = json.loads(Path('.local_demo_credentials.json').read_text(encoding='utf-8'))
    OUT.mkdir(exist_ok=True)
    evidence = {'fecha_utc': datetime.now(timezone.utc).isoformat(), 'servidor': BASE, 'comprobaciones': {}}
    checks = evidence['comprobaciones']
    with httpx.Client(base_url=BASE, timeout=20, trust_env=False) as client:
        sessions = []

        def call(method, path, expected, headers=None, **kwargs):
            r = client.request(method, path, headers=headers, **kwargs)
            if r.status_code != expected:
                raise RuntimeError(f'{method} {path}: esperado HTTP {expected}, recibido {r.status_code}. Revisa el servidor y los datos demo.')
            return r.json() if r.content else None

        def login(email, role):
            pair = call('POST', API+'/auth/login', 200, json={'email': email, 'password': creds[email]['password']})
            sessions.append(pair['refresh_token'])
            user = pair['usuario']
            assert user['rol'] == role and user['tenant_id'] == creds[email]['tenant_id'], 'Cuenta demo no coincide'
            return {'Authorization': 'Bearer '+pair['access_token']}, user

        try:
            call('GET', '/health', 200)
            spec = call('GET', '/openapi.json', 200)
            assert REQ in spec['paths'] and 'BearerJWT' in spec['components']['securitySchemes']
            checks['salud_y_openapi'] = 200
            for origin in ('http://localhost:53000', 'http://127.0.0.1:53001'):
                r = client.options(REQ, headers={'Origin': origin, 'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'authorization,content-type'})
                assert r.status_code == 200 and r.headers.get('access-control-allow-origin') == origin
            r = client.options(REQ, headers={'Origin': 'https://no-autorizado.example', 'Access-Control-Request-Method': 'POST'})
            assert r.status_code == 400 and 'access-control-allow-origin' not in r.headers
            checks.update(cors_local=200, cors_externo_rechazado=400)
            ah, a = login('admin@grupoitaca.test', 'admin_empresa')
            bh, b = login('admin@andinaretail.test', 'admin_empresa')
            gh, g = login('gerente@grupoitaca.test', 'gerente_unidad')
            dh, d = login('analista@grupoitaca.test', 'analista_gdh')
            bgh, bg = login('gerente@andinaretail.test', 'gerente_unidad')
            bdh, bd = login('analista@andinaretail.test', 'analista_gdh')
            call('POST', API+'/auth/login', 403, json={'email':'rosa.quispe@grupoitaca.test','password':creds['rosa.quispe@grupoitaca.test']['password']})
            assert a['tenant_id'] == g['tenant_id'] == d['tenant_id'] != b['tenant_id'] == bg['tenant_id'] == bd['tenant_id'] and g['unidad_id']
            checks['login_6_usuarios_2_empresas'] = 200
            checks['cuenta_inactiva'] = 403
            all_a = call('GET', API+'/org/puestos', 200, ah, params={'size': 100})
            all_b = call('GET', API+'/org/puestos', 200, bh, params={'size': 100})
            evidence['empresas'] = {'A': {'id': a['tenant_id'], 'puestos': all_a['total']}, 'B': {'id': b['tenant_id'], 'puestos': all_b['total']}}
            candidates = call('GET', API+'/org/puestos', 200, gh, params={'estado': 'activo', 'size': 100})['items']
            p = next((p for p in candidates if p['tiene_mof']), None)
            if not p:
                raise RuntimeError('La unidad demo del gerente no contiene un puesto activo con MOF.')
            pid = p['id']; unit = g['unidad_id']
            detail = call('GET', API+f'/org/puestos/{pid}', 200, gh)
            call('GET', API+f'/org/puestos/{pid}', 404, bh)
            checks['empresa_B_no_lee_puesto_A'] = 404
            checks['consulta_mof'] = 200
            status = call('GET', API+'/org/organigrama/estado', 200, gh, params={'unidad_id': unit})
            data = {'puesto_id': pid, 'motivo': 'S6 DEMO: contratación para pruebas de integración.', 'cantidad': 2,
                    'fecha_requerida': str(hoy()+timedelta(days=30)), 'perfil_version': detail['mof']['version']}
            if status['estado'] != 'validado':
                call('POST', REQ, 409, gh, json=data)
                checks['organigrama_borrador_rechazado'] = 409
                status = call('POST', API+'/org/organigrama/validar', 200, gh, json={'unidad_id': unit, 'revision': status['revision']})
            else:
                checks['organigrama_borrador_rechazado'] = 'No ejecutado: unidad ya validada (cubierto por pytest)'
            assert status['estado'] == 'validado'
            evidence['unidad_validada'] = status
            call('POST', REQ, 403, ah, json=data)
            call('POST', REQ, 403, dh, json=data)
            call('POST', REQ, 422, gh, json={**data, 'cantidad': 0})
            call('POST', REQ, 422, gh, json={**data, 'tenant_id': b['tenant_id']})
            call('POST', REQ, 409, gh, json={**data, 'perfil_version': detail['mof']['version']+1})
            call('GET', REQ, 401)
            checks.update(admin_no_solicita=403, gdh_no_solicita=403, cantidad_invalida=422, tenant_en_cuerpo_rechazado=422, perfil_obsoleto=409, sin_jwt=401)
            req = call('POST', REQ, 201, gh, json=data)
            path = REQ+'/'+req['id']
            assert req['estado']=='borrador' and req['perfil_version']==detail['mof']['version'] and req['perfil_snapshot']['mof']['funciones_principales']
            call('GET', path, 404, dh)
            call('GET', path, 404, bgh)
            call('PATCH', path, 404, bgh, json={'cantidad':5})
            call('POST', path+'/enviar', 404, bgh)
            call('POST', REQ, 404, bgh, json=data)
            call('POST', path+'/aprobar', 403, gh)
            sent = call('POST', path+'/enviar', 200, gh)
            assert sent['estado']=='enviada'
            call('GET', path, 404, bdh)
            call('POST', path+'/aprobar', 404, bdh)
            call('GET', path+'/historial', 404, bdh)
            checks.update(B_gerente_no_lee_solicitud_A=404, B_gerente_no_modifica_A=404, B_gerente_no_envia_A=404, B_gerente_no_solicita_puesto_A=404, B_GDH_no_lee_A=404, B_GDH_no_aprueba_A=404, B_GDH_no_lee_historial_A=404)
            inbox = call('GET', REQ, 200, dh, params={'estado':'enviada','puesto_id':pid,'size':100})
            assert any(x['id']==req['id'] for x in inbox['items'])
            call('POST', path+'/enviar', 409, gh)
            call('POST', path+'/observar', 422, dh, json={'comentario_gdh':' '})
            observed = call('POST', path+'/observar', 200, dh, json={'comentario_gdh':'Especificar duración del contrato de prueba.'})
            assert observed['estado']=='observada' and observed['comentario_gdh']
            corrected = call('PATCH', path, 200, gh, json={'motivo':'S6 DEMO: contrato temporal de tres meses.'})
            resent = call('POST', path+'/enviar', 200, gh)
            approved = call('POST', path+'/aprobar', 200, dh)
            assert resent['estado']=='enviada' and approved['estado']=='aprobada' and approved['revisado_por']==d['id']
            call('POST', path+'/aprobar', 409, dh)
            history = call('GET', path+'/historial', 200, dh, params={'size':100})['items']
            transitions = [x for x in history if x['campo']=='estado']
            assert {(x['valor_anterior'],x['valor_nuevo']) for x in transitions} >= {(None,'borrador'),('borrador','enviada'),('enviada','observada'),('observada','enviada'),('enviada','aprobada')}
            checks.update(crear_borrador=201, borrador_oculto_GDH=404, gerente_no_aprueba=403, enviar=200, doble_envio=409,
                          observacion_vacia=422, observar=200, corregir=200, reenviar=200, aprobar=200, doble_aprobacion=409, historial=200)
            evidence['solicitud'] = {k: approved[k] for k in ('id','puesto_id','puesto_nombre','unidad_id','solicitante_nombre','cantidad','motivo','fecha_requerida','estado','perfil_version','perfil_actual_version','perfil_desactualizado','revisado_por','revisado_en')}
            evidence['transiciones_auditadas'] = list(reversed(transitions))
            evidence['alcance'] = 'HTTP real local, incluyendo aislamiento de solicitudes entre gerentes/GDH de dos empresas. No demuestra Redis por sí solo.'
            (OUT/'S6_Diego_evidencia.json').write_text(json.dumps(evidence, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
            (OUT/'S6_Diego_OpenAPI_real.json').write_text(json.dumps(spec, ensure_ascii=False, indent=2)+'\n', encoding='utf-8')
            print(json.dumps(evidence, ensure_ascii=False, indent=2))
            print('S6 OK. Evidencias en .local_evidencias/ (sin JWT ni contraseñas).')
        finally:
            for refresh in sessions:
                try:
                    client.post(API+'/auth/logout', json={'refresh_token': refresh})
                except httpx.HTTPError:
                    pass


if __name__=='__main__':
    main()
