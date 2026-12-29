"""Pruebas S9-2: cálculo de indicadores y reglas de la terna (sin base de datos)."""
import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
from uuid import UUID

import pytest

from app.core.errors import BusinessRule, Conflict
from app.modules.indicadores.calculo import Postulacion, Proceso, calcular, validar_terna

EJEMPLO = Path(__file__).resolve().parents[2] / 'docs' / 'indicadores' / 'ejemplo_indicadores.json'
INICIO = datetime(2026, 12, 1, 9, tzinfo=timezone.utc)


def uid(n):
    return UUID(int=n)


def datos():
    procesos = [
        Proceso(uid(1), 'Analista de Contenidos', 'cerrada', INICIO, INICIO + timedelta(days=4), INICIO + timedelta(days=18, hours=12)),
        Proceso(uid(2), 'Asesor de Atención al Cliente', 'publicada', INICIO + timedelta(days=10), INICIO + timedelta(days=12), None),
        Proceso(uid(3), 'Diseñador Gráfico', 'publicada', INICIO + timedelta(days=20), INICIO + timedelta(days=24), None)]
    postulaciones, n = [], 100
    # convocatoria, fuente, [(puntaje, cumple, decisión, en terna)]
    for conv, fuente, filas in [
        (1, 'linkedin', [(92, True, 'pasa', True), (81, True, 'pasa', True), (74, True, 'pasa', False), (40, False, 'no_pasa', False)]),
        (1, 'facebook', [(66, True, 'pasa', True), (35, False, 'no_pasa', False), (30, False, 'pendiente', False)]),
        (1, None, [(58, True, 'pendiente', False)]),
        (2, 'linkedin', [(70, True, 'pendiente', False), (None, None, 'pendiente', False)]),
        (2, 'facebook', [(52, False, 'pendiente', False), (61, True, 'pendiente', False), (48, False, 'pendiente', False)]),
        (2, 'bolsa', [(None, None, 'pendiente', False)])]:
        for puntaje, cumple, decision, terna in filas:
            postulaciones.append(Postulacion(uid(n), uid(conv), fuente, puntaje, cumple, decision, terna)); n += 1
    return procesos, postulaciones


def test_ejemplo_del_contrato_es_el_resultado_real():
    assert calcular(*datos()).model_dump(mode='json') == json.loads(EJEMPLO.read_text(encoding='utf-8'))


def test_por_convocatoria():
    r = calcular(*datos()); a, b, c = r.convocatorias
    assert (a.postulantes, a.evaluados, a.cumplen_minimos, a.revisados, a.pasan, a.en_terna) == (8, 8, 5, 6, 4, 3)
    assert (a.dias_solicitud_a_terna, a.dias_publicacion_a_terna) == (18.5, 14.5)
    assert (b.postulantes, b.evaluados, b.dias_publicacion_a_terna) == (6, 4, None)
    assert c.postulantes == 0  # una convocatoria sin postulantes también aparece
    assert (r.resumen.postulantes, r.resumen.con_terna, r.resumen.dias_solicitud_a_terna) == (14, 1, 18.5)


def test_fuentes_ordenadas_por_calidad_y_no_por_cantidad():
    fuentes = calcular(*datos()).fuentes
    r = {f.fuente: f for f in fuentes}
    assert [f.fuente for f in fuentes] == ['linkedin', 'facebook', 'directo', 'bolsa']
    assert (r['linkedin'].evaluados, r['linkedin'].porcentaje_cumplen, r['linkedin'].puntaje_promedio) == (5, 80.0, 71.4)
    # 1 de 1 es 100 %, pero no se pone por encima de fuentes con más datos.
    assert r['directo'].porcentaje_cumplen == 100 and r['directo'].pocos_datos
    assert r['bolsa'].porcentaje_cumplen is None and r['bolsa'].puntaje_promedio is None


def test_no_cuenta_postulaciones_de_otras_convocatorias():
    procesos, postulaciones = datos()
    r = calcular(procesos[1:2], postulaciones)
    assert r.resumen.postulantes == 6 and sum(f.postulantes for f in r.fuentes) == 6


def test_sin_datos():
    r = calcular([], [])
    assert r.resumen.postulantes == 0 and r.resumen.dias_solicitud_a_terna is None and r.fuentes == []


def test_fechas_imposibles_no_dan_dias_negativos():
    r = calcular([Proceso(uid(1), 'x', 'publicada', INICIO, INICIO, INICIO - timedelta(days=1))], [])
    assert r.convocatorias[0].dias_solicitud_a_terna is None


def candidatos():
    return [Postulacion(uid(1), uid(9), puntaje=30, decision='pasa'), Postulacion(uid(2), uid(9), puntaje=95, decision='pendiente'),
            Postulacion(uid(3), uid(9), puntaje=90, decision='no_pasa')]


@pytest.mark.parametrize('estado', ['publicada', 'cerrada'])
def test_terna_valida_aunque_el_puntaje_sea_bajo(estado):
    assert [p.id for p in validar_terna(estado, candidatos(), [uid(1)])] == [uid(1)]


@pytest.mark.parametrize('elegidos, motivo', [
    ([], 'vacío'), ([1, 1], 'repetidos'), ([1, 7], 'no encontrado'), ([2], 'sin aprobar por GDH'), ([1, 3], 'sin aprobar por GDH')])
def test_terna_invalida(elegidos, motivo):
    with pytest.raises(BusinessRule) as e:
        validar_terna('publicada', candidatos(), [uid(i) for i in elegidos])
    assert e.value.detalles[0]['motivo'] == motivo


@pytest.mark.parametrize('estado', ['borrador', 'en_revision'])
def test_terna_requiere_convocatoria_publicada(estado):
    with pytest.raises(Conflict):
        validar_terna(estado, candidatos(), [uid(1)])
