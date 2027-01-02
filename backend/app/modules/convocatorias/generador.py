"""S6-N2: generadores de texto de convocatoria.

El servicio solo conoce la interfaz `Generador`. Para cambiar de proveedor (por ejemplo, un modelo de IA)
se agrega otra clase con el mismo método `generar` y se devuelve en `obtener_generador`; las rutas,
la base de datos y el frontend no cambian.

La entrada es el `perfil_snapshot` del requerimiento (no el MOF vigente), para que el resultado se
pueda reproducir aunque el MOF se edite después. El motivo del requerimiento es interno y no se publica.
"""
import re
from dataclasses import dataclass
from datetime import date
from typing import Protocol

MAX_REDES = 3000  # límite de una publicación de LinkedIn
MAX_BOLSA = 10000


@dataclass(frozen=True)
class Entrada:
    empresa: str
    perfil: dict
    cantidad: int
    fecha_requerida: date


@dataclass(frozen=True)
class Resultado:
    titulo: str
    texto_redes: str
    texto_bolsa: str


class Generador(Protocol):
    nombre: str
    version: str

    def generar(self, entrada: Entrada) -> Resultado: ...


def _recortar(texto: str, limite: int) -> str:
    texto = (texto or '').strip()
    return texto if len(texto) <= limite else texto[: limite - 1].rstrip() + '…'


def _unir(partes: list[str], cierre: str, limite: int) -> str:
    """Une las secciones y recorta solo el cuerpo: el cierre (CTA, aviso legal) siempre queda completo."""
    cuerpo = _recortar('\n\n'.join(partes), limite - len(cierre) - 2)
    return f'{cuerpo}\n\n{cierre}'


def _items(lista, maximo: int, largo: int = 200) -> list[str]:
    return [_recortar(str(x), largo) for x in (lista or []) if str(x).strip()][:maximo]


def _hashtag(nombre: str) -> str:
    palabras = re.findall(r'\w+', nombre)
    return '#' + ''.join(p[:1].upper() + p[1:] for p in palabras) if palabras else ''


class GeneradorPlantilla:
    """Generador determinista con plantillas. No usa servicios externos ni envía datos fuera del sistema."""

    nombre = 'plantilla'
    version = '1'

    def generar(self, entrada: Entrada) -> Resultado:
        perfil = entrada.perfil
        mof = perfil.get('mof') or {}
        puesto = perfil['puesto_nombre']
        area = perfil['area_nombre']
        vacantes = f"{entrada.cantidad} vacante{'s' if entrada.cantidad != 1 else ''}"
        titulo = _recortar(f'{puesto} – {area}', 200)
        return Resultado(titulo=titulo, texto_redes=self._redes(entrada, mof, puesto, area, vacantes),
                         texto_bolsa=self._bolsa(entrada, mof, titulo, area))

    def _redes(self, entrada, mof, puesto, area, vacantes) -> str:
        partes = [f'📢 ¡En {entrada.empresa} buscamos {puesto}!']
        if mof.get('mision'):
            partes.append(_recortar(mof['mision'], 300))
        for encabezado, lista, maximo in (('🔹 Lo que harás:', mof.get('funciones_principales'), 3),
                                          ('✅ Buscamos:', mof.get('requisitos_minimos'), 4),
                                          ('⭐ Suma si tienes:', mof.get('requisitos_deseables'), 3)):
            items = _items(lista, maximo)
            if items:
                partes.append('\n'.join([encabezado] + [f'• {x}' for x in items]))
        partes.append(f'📍 Área: {area} · {vacantes}')
        hashtags = ' '.join(h for h in ('#Empleo', '#Convocatoria', '#TrabajoEnPerú', _hashtag(puesto)) if h)
        return _unir(partes, f'¡Postula y forma parte del equipo!\n\n{hashtags}', MAX_REDES)

    def _bolsa(self, entrada, mof, titulo, area) -> str:
        partes = [titulo, '\n'.join([
            f'Empresa: {entrada.empresa}',
            f'Área: {area}',
            f'Vacantes: {entrada.cantidad}',
            f"Incorporación estimada: {entrada.fecha_requerida.strftime('%d/%m/%Y')}",
        ])]
        if mof.get('mision'):
            partes.append('Objetivo del puesto\n' + _recortar(mof['mision'], 2000))
        for encabezado, clave in (('Funciones principales', 'funciones_principales'),
                                  ('Responsabilidades', 'responsabilidades'),
                                  ('Requisitos mínimos', 'requisitos_minimos'),
                                  ('Requisitos deseables', 'requisitos_deseables'),
                                  ('Competencias', 'competencias_blandas')):
            items = _items(mof.get(clave), 15, 500)
            if items:
                partes.append('\n'.join([encabezado] + [f'- {x}' for x in items]))
        return _unir(partes, 'Postulación: completa el formulario del enlace de esta convocatoria. '
                     'Tus datos personales se tratan conforme a la Ley N.º 29733, Ley de Protección de Datos Personales.',
                     MAX_BOLSA)


def obtener_generador() -> Generador:
    return GeneradorPlantilla()
