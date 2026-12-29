"""S7-1: publica por la API las 2 convocatorias de ejemplo y guarda enlaces y piezas gráficas.

    python scripts/generar_publicacion_s7.py

- entregas/S7_Dandy_Pieza_<código>_<formato>.png
- entregas/S7_Dandy_Publicacion_ejemplo.json : respuestas de publicar, enlaces y cerrar.
- entregas/S7_Dandy_API.json                 : especificación OpenAPI.

Base en memoria, MOF y color de EJEMPLO (sin logo real) hasta recibir la marca de cada empresa.
"""
import json

from generar_convocatorias_s6 import API, ENTREGAS, app, generar, settings


def main():
    settings.app_public_url = 'https://app.example.test'
    c, call, gdh, ejemplos = generar()
    salida = []
    for e in ejemplos:
        path = f"/convocatorias/{e['response_201']['id']}"
        call('POST', path + '/enviar-revision', gdh)
        publicada = call('POST', path + '/publicar', gdh)
        for formato in ('cuadrada', 'historia', 'horizontal'):
            r = c.get(f'{API}{path}/pieza', headers=gdh, params={'formato': formato})
            assert r.status_code == 200, r.text
            (ENTREGAS / f"S7_Dandy_Pieza_{e['puesto']}_{formato}.png").write_bytes(r.content)
        salida.append({'puesto': e['puesto'], 'publicar_200': publicada, 'enlaces_200': call('GET', path + '/enlaces', gdh)})
    salida[-1]['cerrar_200'] = call('POST', path + '/cerrar', gdh)
    for nombre, dato in (('Publicacion_ejemplo', {'nota': 'Datos de ejemplo (app/seed.py).', 'convocatorias': salida}), ('API', app.openapi())):
        (ENTREGAS / f'S7_Dandy_{nombre}.json').write_text(json.dumps(dato, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    print('Entregables en', ENTREGAS)


if __name__ == '__main__':
    main()
