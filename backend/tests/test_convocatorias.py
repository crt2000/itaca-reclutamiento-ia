"""Pruebas S6-N2: convocatoria generada desde el perfil de una solicitud aprobada."""
from datetime import date

import pytest

from app.modules.convocatorias import service as conv_service
from app.modules.convocatorias.generador import MAX_BOLSA, MAX_REDES, Entrada, GeneradorPlantilla, Resultado
from tests.test_recruitment import API, REQ, body, create, ctx, valid  # noqa: F401  (fixture ctx)

CONV = API + '/convocatorias'


def aprobada(client, ctx):
    h = ctx['headers']
    req = create(client, ctx)
    assert client.post(f"{REQ}/{req['id']}/enviar", headers=h['ger-a']).status_code == 200
    r = client.post(f"{REQ}/{req['id']}/aprobar", headers=h['gdh-a'])
    assert r.status_code == 200, r.text
    return r.json()


def generar(client, ctx, req):
    r = client.post(CONV, headers=ctx['headers']['gdh-a'], json={'requerimiento_id': req['id']})
    assert r.status_code == 201, r.text
    return r.json()


def test_flujo_completo_y_auditoria(client, ctx):
    h = ctx['headers']; gdh = h['gdh-a']
    req = aprobada(client, ctx)
    conv = generar(client, ctx, req); path = f"{CONV}/{conv['id']}"
    assert conv['estado'] == 'borrador' and conv['generador'] == 'plantilla' and conv['editado'] is False
    assert conv['titulo'] == 'Diseñador Gráfico – Diseño'
    assert 'Diseñar flyers' in conv['texto_redes'] and 'Diseñar flyers' in conv['texto_bolsa']
    assert 'Empresa A' in conv['texto_bolsa'] and 'Vacantes: 2\n' in conv['texto_bolsa']
    # El motivo de la solicitud es interno: nunca aparece en el texto publicable.
    assert 'Necesidad de personal' not in conv['texto_redes'] + conv['texto_bolsa']
    assert conv['perfil_version'] == 1 and conv['perfil_desactualizado'] is False
    assert conv['cantidad'] == 2 and conv['requerimiento_id'] == req['id']

    assert client.post(CONV, headers=gdh, json={'requerimiento_id': req['id']}).status_code == 409

    r = client.patch(path, headers=gdh, json={'texto_redes': '¡Únete a nuestro equipo de diseño! Postula hoy.'})
    assert r.status_code == 200 and r.json()['editado'] is True
    assert client.patch(path, headers=gdh, json={'titulo': None}).status_code == 422
    assert client.patch(path, headers=gdh, json={'texto_redes': 'corto'}).status_code == 422
    r = client.post(path + '/regenerar', headers=gdh)
    assert r.status_code == 200 and r.json()['editado'] is False and 'Diseñar flyers' in r.json()['texto_redes']

    assert client.post(path + '/publicar', headers=gdh).status_code == 409  # aún en borrador
    assert client.post(path + '/enviar-revision', headers=gdh).json()['estado'] == 'en_revision'
    assert client.post(path + '/regenerar', headers=gdh).status_code == 409
    assert client.patch(path, headers=gdh, json={'titulo': 'Diseñador Gráfico Junior'}).status_code == 200
    assert client.post(path + '/devolver', headers=gdh, json={'comentario_revision': '  '}).status_code == 422
    r = client.post(path + '/devolver', headers=gdh, json={'comentario_revision': 'Agregar modalidad de trabajo.'})
    assert r.json()['estado'] == 'borrador' and r.json()['comentario_revision'] == 'Agregar modalidad de trabajo.'
    r = client.post(path + '/enviar-revision', headers=gdh)
    assert r.json()['estado'] == 'en_revision' and r.json()['comentario_revision'] is None

    pub = client.post(path + '/publicar', headers=gdh).json()
    assert pub['estado'] == 'publicada' and pub['publicado_por'] and pub['publicado_en']
    assert client.patch(path, headers=gdh, json={'titulo': 'Otro título'}).status_code == 409
    assert client.post(path + '/devolver', headers=gdh, json={'comentario_revision': 'x'}).status_code == 409

    hist = client.get(path + '/historial', headers=gdh, params={'size': 100}).json()
    acciones = {(i['accion'], i['campo']) for i in hist['items']}
    assert ('crear', 'texto_redes') in acciones and ('publicar', 'estado') in acciones
    assert all(i['entidad'] == 'convocatoria' for i in hist['items'])
    assert client.get(CONV, headers=gdh, params={'estado': 'publicada'}).json()['total'] == 1


def test_solo_solicitud_aprobada(client, ctx):
    h = ctx['headers']; gdh = h['gdh-a']
    req = create(client, ctx)
    # Borrador: GDH ni siquiera lo ve.
    assert client.post(CONV, headers=gdh, json={'requerimiento_id': req['id']}).status_code == 404
    client.post(f"{REQ}/{req['id']}/enviar", headers=h['ger-a'])
    r = client.post(CONV, headers=gdh, json={'requerimiento_id': req['id']})
    assert r.status_code == 409 and 'aprobada' in r.json()['error']['mensaje']
    client.post(f"{REQ}/{req['id']}/observar", headers=gdh, json={'comentario_gdh': 'Precisar fecha.'})
    assert client.post(CONV, headers=gdh, json={'requerimiento_id': req['id']}).status_code == 409


def test_permisos_y_aislamiento(client, ctx):
    h = ctx['headers']
    req = aprobada(client, ctx)
    assert client.post(CONV, headers=h['ger-a'], json={'requerimiento_id': req['id']}).status_code == 403
    assert client.post(CONV, headers=h['gdh-b'], json={'requerimiento_id': req['id']}).status_code == 404
    conv = generar(client, ctx, req); path = f"{CONV}/{conv['id']}"
    # El gerente de la unidad consulta, pero no edita ni publica.
    assert client.get(path, headers=h['ger-a']).status_code == 200
    assert client.get(CONV, headers=h['ger-a2']).json()['total'] == 1
    assert client.patch(path, headers=h['ger-a'], json={'titulo': 'Cambio del gerente'}).status_code == 403
    assert client.post(path + '/publicar', headers=h['ger-a']).status_code == 403
    # Otra unidad, otra empresa y postulante no la ven.
    assert client.get(path, headers=h['ger-other']).status_code == 404
    assert client.get(CONV, headers=h['ger-other']).json()['total'] == 0
    assert client.get(path, headers=h['gdh-b']).status_code == 404
    assert client.get(CONV, headers=h['gdh-b']).json()['total'] == 0
    assert client.patch(path, headers=h['gdh-b'], json={'titulo': 'Intento de otra empresa'}).status_code == 404
    assert client.get(path, headers=h['post-a']).status_code == 403
    assert client.get(path).status_code == 403  # admin de empresa: sin permiso de reclutamiento


def test_perfil_cambiado_exige_confirmar_al_publicar(client, ctx):
    gdh = ctx['headers']['gdh-a']
    req = aprobada(client, ctx)
    conv = generar(client, ctx, req); path = f"{CONV}/{conv['id']}"
    r = client.put(f"{API}/org/puestos/{ctx['pid']}/mof", json={'funciones_principales': ['Nueva función']})
    assert r.status_code == 200 and r.json()['version'] == 2
    d = client.get(path, headers=gdh).json()
    assert d['perfil_desactualizado'] is True and d['perfil_version'] == 1 and d['perfil_actual_version'] == 2
    # Regenerar usa el perfil congelado de la solicitud, no el MOF vigente.
    assert 'Nueva función' not in client.post(path + '/regenerar', headers=gdh).json()['texto_redes']
    client.post(path + '/enviar-revision', headers=gdh)
    r = client.post(path + '/publicar', headers=gdh)
    assert r.status_code == 409 and 'perfil_revisado' in r.json()['error']['mensaje']
    r = client.post(path + '/publicar', headers=gdh, json={'perfil_revisado': True})
    assert r.status_code == 200 and r.json()['estado'] == 'publicada'


def test_generador_intercambiable(client, ctx, monkeypatch):
    class Falso:
        nombre = 'proveedor-prueba'
        version = '9'

        def generar(self, entrada):
            assert entrada.perfil['puesto_nombre'] == 'Diseñador Gráfico' and entrada.cantidad == 2
            return Resultado(titulo='Título de prueba', texto_redes='Texto de redes de prueba suficientemente largo.',
                             texto_bolsa='Texto de bolsa de prueba ' * 3)

    monkeypatch.setattr(conv_service, 'obtener_generador', lambda: Falso())
    conv = generar(client, ctx, aprobada(client, ctx))
    assert conv['generador'] == 'proveedor-prueba' and conv['generador_version'] == '9' and conv['titulo'] == 'Título de prueba'


def perfil(**mof):
    return {'puesto_nombre': 'Asesor de Atención', 'area_nombre': 'Atención al Cliente', 'mof': mof}


def test_plantilla_sin_listas_y_singular():
    r = GeneradorPlantilla().generar(Entrada(empresa='Empresa X', perfil=perfil(mision=None), cantidad=1, fecha_requerida=date(2027, 2, 1)))
    assert r.titulo == 'Asesor de Atención – Atención al Cliente'
    assert '1 vacante' in r.texto_redes and '1 vacantes' not in r.texto_redes
    assert 'Lo que harás' not in r.texto_redes and 'Funciones principales' not in r.texto_bolsa
    assert '#AsesorDeAtención' in r.texto_redes and '01/02/2027' in r.texto_bolsa
    assert 'Ley N.º 29733' in r.texto_bolsa


def test_plantilla_respeta_limites():
    largo = 'x' * 500
    r = GeneradorPlantilla().generar(Entrada(empresa='Empresa X', perfil=perfil(
        mision='m' * 2000, funciones_principales=[largo] * 50, requisitos_minimos=[largo] * 50,
        requisitos_deseables=[largo] * 50), cantidad=3, fecha_requerida=date(2027, 1, 1)))
    assert len(r.texto_redes) <= MAX_REDES
    assert r.texto_redes.count('🔹') == 1 and r.texto_redes.count('• ') == 10  # 3 + 4 + 3 viñetas
    assert r.texto_redes.rstrip().endswith('#AsesorDeAtención')
    # Cuerpo recortado al límite, pero el aviso de datos personales nunca se pierde.
    assert len(r.texto_bolsa) <= MAX_BOLSA and r.texto_bolsa.endswith('Ley de Protección de Datos Personales.')


@pytest.mark.parametrize('cantidad', [1, 5])
def test_plantilla_es_determinista(cantidad):
    e = Entrada(empresa='Empresa X', perfil=perfil(funciones_principales=['Atender']), cantidad=cantidad, fecha_requerida=date(2027, 1, 1))
    assert GeneradorPlantilla().generar(e) == GeneradorPlantilla().generar(e)
