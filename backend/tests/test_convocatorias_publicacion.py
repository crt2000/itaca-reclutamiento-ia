"""Pruebas S7-1: enlaces por canal, cierre, texto no discriminatorio y pieza gráfica."""
import base64
import io
from urllib.parse import parse_qs, urlsplit
from uuid import UUID

import pytest
from PIL import Image
from sqlalchemy import select

from app.core.config import settings
from app.core.errors import BusinessRule
from app.modules.auth_tenant.models import BaseConfig
from app.modules.convocatorias.enlaces import FUENTES
from app.modules.convocatorias.models import Convocatoria
from app.modules.convocatorias.pieza import FORMATOS, Contenido, generar_pieza, leer_marca
from app.modules.convocatorias.revision_texto import criterios
from tests.test_convocatorias import CONV, aprobada, generar
from tests.test_recruitment import API, ctx  # noqa: F401  (fixture ctx)


def publicada(client, ctx):
    gdh = ctx['headers']['gdh-a']
    conv = generar(client, ctx, aprobada(client, ctx))
    path = f"{CONV}/{conv['id']}"
    client.post(path + '/enviar-revision', headers=gdh)
    r = client.post(path + '/publicar', headers=gdh)
    assert r.status_code == 200, r.text
    return conv['id'], path


def imagen(contenido: bytes) -> Image.Image:
    im = Image.open(io.BytesIO(contenido))
    im.load()
    return im


def logo_base64(color=(200, 30, 30), tamano=(300, 100)) -> str:
    salida = io.BytesIO()
    Image.new('RGB', tamano, color).save(salida, 'PNG')
    return base64.b64encode(salida.getvalue()).decode()


# ---------- enlaces ----------
def test_enlaces_por_canal_solo_publicada(client, ctx, monkeypatch):
    h = ctx['headers']; gdh = h['gdh-a']
    monkeypatch.setattr(settings, 'app_public_url', 'https://app.example.test/')
    conv = generar(client, ctx, aprobada(client, ctx)); path = f"{CONV}/{conv['id']}"
    assert client.get(path + '/enlaces', headers=gdh).status_code == 409  # borrador
    client.post(path + '/enviar-revision', headers=gdh)
    assert client.get(path + '/enlaces', headers=gdh).status_code == 409  # en revisión
    client.post(path + '/publicar', headers=gdh)
    r = client.get(path + '/enlaces', headers=gdh)
    assert r.status_code == 200, r.text
    enlaces = {e['fuente']: e['url'] for e in r.json()['enlaces']}
    assert set(enlaces) == set(FUENTES) and {'linkedin', 'facebook', 'bolsa'} <= set(enlaces)
    for fuente, url in enlaces.items():
        partes = urlsplit(url)
        assert (partes.scheme, partes.netloc, partes.path) == ('https', 'app.example.test', '/')
        assert parse_qs(partes.query) == {'convocatoria': [conv['id']], 'f': [fuente]}
    # Mismos permisos y aislamiento que la convocatoria.
    assert client.get(path + '/enlaces', headers=h['ger-a']).status_code == 200
    assert client.get(path + '/enlaces', headers=h['ger-other']).status_code == 404
    assert client.get(path + '/enlaces', headers=h['gdh-b']).status_code == 404
    assert client.get(path + '/enlaces', headers=h['post-a']).status_code == 403


def test_enlaces_sin_direccion_publica(client, ctx, monkeypatch):
    gdh = ctx['headers']['gdh-a']
    _, path = publicada(client, ctx)
    monkeypatch.setattr(settings, 'app_public_url', '')
    assert client.get(path + '/enlaces', headers=gdh).json()['enlaces'][0]['url'].startswith('http://localhost:8080/?')
    monkeypatch.setattr(settings, 'demo_mode', False)  # fuera de demo no se inventa una dirección
    assert client.get(path + '/enlaces', headers=gdh).status_code == 503
    monkeypatch.setattr(settings, 'app_public_url', 'javascript:alert(1)')
    assert client.get(path + '/enlaces', headers=gdh).status_code == 503


# ---------- cierre ----------
def test_cerrar(client, ctx, SessionTest):
    h = ctx['headers']; gdh = h['gdh-a']
    conv = generar(client, ctx, aprobada(client, ctx)); path = f"{CONV}/{conv['id']}"
    assert client.post(path + '/cerrar', headers=gdh).status_code == 409  # solo una publicada
    client.post(path + '/enviar-revision', headers=gdh); client.post(path + '/publicar', headers=gdh)
    assert client.post(path + '/cerrar', headers=h['ger-a']).status_code == 403
    assert client.post(path + '/cerrar', headers=h['gdh-b']).status_code == 404
    r = client.post(path + '/cerrar', headers=gdh)
    assert r.status_code == 200 and r.json()['estado'] == 'cerrada' and r.json()['cerrado_por'] and r.json()['cerrado_en']
    assert r.json()['publicado_en']  # conserva cuándo se publicó
    for accion in ('cerrar', 'publicar', 'enviar-revision', 'regenerar'):
        assert client.post(f'{path}/{accion}', headers=gdh).status_code == 409
    assert client.get(path + '/enlaces', headers=gdh).status_code == 409
    assert client.get(path + '/pieza', headers=gdh).status_code == 409
    assert client.get(CONV, headers=gdh, params={'estado': 'cerrada'}).json()['total'] == 1
    hist = client.get(path + '/historial', headers=gdh, params={'size': 100}).json()['items']
    assert ('cerrar', 'estado', 'publicada', 'cerrada') in {(i['accion'], i['campo'], i['valor_anterior'], i['valor_nuevo']) for i in hist}
    with SessionTest() as db:
        assert db.scalar(select(Convocatoria.estado).where(Convocatoria.id == UUID(conv['id']))) == 'cerrada'


# ---------- RN-CON-02 ----------
@pytest.mark.parametrize('texto, esperado', [
    ('Edad: 25 a 35 años', 'edad'), ('Edad máxima 40', 'edad'), ('Tener entre 20 y 30 años', 'edad'),
    ('Menores de 35 años', 'edad'), ('No mayor de 30 años', 'edad'), ('Hasta 28 años', 'edad'),
    ('Sexo masculino', 'sexo'), ('Solo varones', 'sexo'), ('Se busca SEÑORITA para recepción', 'sexo'),
    ('Estado civil: soltero', 'estado civil'), ('Persona soltera', 'estado civil'), ('Sin hijos', 'situación familiar'),
    ('Enviar CV con foto', 'foto'), ('Adjuntar fotografía', 'foto'), ('Foto reciente', 'foto'),
    ('Buena presencia', 'apariencia'), ('Nacionalidad peruana', 'origen'), ('Religión católica', 'religión'),
    ('Sin discapacidad', 'discapacidad'),
])
def test_detecta_requisitos_discriminatorios(texto, esperado):
    assert esperado in criterios(texto)


@pytest.mark.parametrize('texto', [
    '3 años de experiencia en ventas', 'Mayor a 10 años de experiencia', 'De 10 a 15 años de experiencia',
    'Hasta 10 años en puestos similares', 'Atención a personas de la tercera edad', 'Edición de fotografía y video',
    'Portafolio de fotografía de producto', 'Ser mayor de edad', 'Mayor de 18 años', 'Trabajo en equipo multigénero',
    'Todos pueden postular, sin distinción de sexo, edad, estado civil o religión.', 'Taller para mujeres emprendedoras',
    'Empresa con 25 años en el mercado', 'Universidad con más de 50 años',
])
def test_no_marca_textos_validos(texto):
    assert criterios(texto) == []


def test_publicar_bloquea_texto_discriminatorio(client, ctx):
    gdh = ctx['headers']['gdh-a']
    conv = generar(client, ctx, aprobada(client, ctx)); path = f"{CONV}/{conv['id']}"
    assert conv['alertas_texto'] == []
    r = client.patch(path, headers=gdh, json={'texto_redes': 'Buscamos diseñador.\nEdad máxima 30 años.\nBuena presencia.'})
    assert {a['criterio'] for a in r.json()['alertas_texto']} == {'edad', 'apariencia'}
    client.post(path + '/enviar-revision', headers=gdh)
    r = client.post(path + '/publicar', headers=gdh)
    assert r.status_code == 422 and 'RN-CON-02' in r.json()['error']['mensaje']
    assert {d['campo'] for d in r.json()['error']['detalles']} == {'texto_redes'}
    assert client.get(path, headers=gdh).json()['estado'] == 'en_revision'
    client.patch(path, headers=gdh, json={'texto_redes': 'Buscamos diseñador con experiencia en marcas.'})
    assert client.post(path + '/publicar', headers=gdh).status_code == 200


# ---------- pieza gráfica ----------
@pytest.mark.parametrize('formato', list(FORMATOS))
def test_pieza_formatos_y_permisos(client, ctx, formato):
    h = ctx['headers']
    _, path = publicada(client, ctx)
    r = client.get(path + '/pieza', headers=h['gdh-a'], params={'formato': formato})
    assert r.status_code == 200 and r.headers['content-type'] == 'image/png'
    assert imagen(r.content).size == FORMATOS[formato]
    assert client.get(path + '/pieza', headers=h['gdh-b']).status_code == 404
    assert client.get(path + '/pieza', headers=h['gdh-a'], params={'formato': 'otro'}).status_code == 422


def test_pieza_usa_marca_de_cada_empresa(client, ctx, SessionTest):
    gdh = ctx['headers']['gdh-a']
    with SessionTest() as db:
        db.add(BaseConfig(clave='marca', valor={'color_primario': '#1F4E79', 'logo_base64': None}, version=1)); db.commit()
    _, path = publicada(client, ctx)
    pie = lambda c: imagen(c).convert('RGB').getpixel((5, 1075))  # noqa: E731
    assert pie(client.get(path + '/pieza', headers=gdh).content) == (0x1F, 0x4E, 0x79)
    # El admin de la empresa define su marca con la API de configuración que ya existe.
    r = client.put(API + '/configuracion/empresa/marca', json={'valor': {'color_primario': '#AA3300', 'logo_base64': logo_base64()}})
    assert r.status_code == 200, r.text
    im = client.get(path + '/pieza', headers=gdh).content
    assert pie(im) == (0xAA, 0x33, 0x00)
    assert (200, 30, 30) in {c for _, c in imagen(im).convert('RGB').crop((72, 0, 400, 170)).getcolors(100000)}
    client.put(API + '/configuracion/empresa/marca', json={'valor': {'color_primario': 'rojo'}})
    r = client.get(path + '/pieza', headers=gdh)
    assert r.status_code == 422 and r.json()['error']['detalles'][0]['campo'] == 'marca.color_primario'


@pytest.mark.parametrize('logo', ['no es base64!!', base64.b64encode(b'hola').decode(), 123, 'A' * 2_000_000,
                                  logo_base64()[:60], logo_base64(tamano=(5000, 5000))])
def test_logo_invalido(logo):
    with pytest.raises(BusinessRule):
        leer_marca({'logo_base64': logo})


def test_pieza_no_publica_requisitos_discriminatorios(client, ctx, monkeypatch):
    from app.modules.convocatorias import service as svc
    client.put(f"{API}/org/puestos/{ctx['pid']}/mof", json={'funciones_principales': ['Diseñar'],
               'requisitos_minimos': ['Manejo de Illustrator', 'Edad entre 20 y 30 años']})
    from tests.test_recruitment import REQ, body, valid
    h = ctx['headers']
    valid(client, h['ger-a'], ctx['unit'])
    req = client.post(REQ, headers=h['ger-a'], json={**body(ctx['pid']), 'perfil_version': 2}).json()
    client.post(f"{REQ}/{req['id']}/enviar", headers=h['ger-a']); client.post(f"{REQ}/{req['id']}/aprobar", headers=h['gdh-a'])
    conv = generar(client, ctx, req)
    assert 'edad' in {a['criterio'] for a in conv['alertas_texto']}  # el texto generado también se avisa
    visto = {}
    monkeypatch.setattr(svc, 'generar_pieza', lambda contenido, marca, formato: visto.update(c=contenido) or b'')
    client.get(f"{CONV}/{conv['id']}/pieza", headers=h['gdh-a'])
    assert visto['c'].requisitos == ['Manejo de Illustrator'] and visto['c'].borrador is True


def test_pieza_textos_extremos():
    for formato, tamano in FORMATOS.items():
        c = Contenido(empresa='E' * 200, puesto='Coordinador de ' + 'Transformación ' * 20, area='A' * 200, vacantes=50,
                      requisitos=['palabra ' * 60] * 20, funciones=['x' * 300] * 20)
        assert imagen(generar_pieza(c, leer_marca({}), formato)).size == tamano
