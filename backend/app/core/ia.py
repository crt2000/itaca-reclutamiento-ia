"""Proveedor de IA reemplazable. Los módulos dependen de `ProveedorIA`, no de un servicio concreto."""
import json
from typing import Protocol, TypeVar

from pydantic import BaseModel, ValidationError

from app.core.config import settings
from app.core.errors import AppError

T = TypeVar('T', bound=BaseModel)
MAX_TOKENS = 16000


class IANoDisponible(AppError):
    status_code = 503
    codigo = 'ia_no_disponible'


class ProveedorIA(Protocol):
    nombre: str
    modelo: str

    def completar(self, instrucciones: str, datos: dict, esquema: type[T]) -> T:
        """`instrucciones` las escribe el equipo; `datos` viene de terceros y nunca se trata como instrucción."""
        ...


class ClaudeIA:
    nombre = 'claude'

    def __init__(self, cliente=None):
        self.modelo = settings.ia_modelo
        if cliente is None:
            try:
                import anthropic
            except ImportError as exc:
                raise IANoDisponible('Falta instalar requirements-ia.txt para usar IA_PROVEEDOR=claude.') from exc
            # Sin clave en .env, el SDK busca las credenciales del entorno.
            cliente = anthropic.Anthropic(api_key=settings.anthropic_api_key or None, timeout=120)
        self.cliente = cliente

    def completar(self, instrucciones: str, datos: dict, esquema: type[T]) -> T:
        try:
            r = self.cliente.beta.messages.parse(
                model=self.modelo, max_tokens=MAX_TOKENS, system=instrucciones,
                # JSON: el texto de terceros no puede cerrar una etiqueta ni salir de su campo.
                messages=[{'role': 'user', 'content': json.dumps(datos, ensure_ascii=False)}],
                output_format=esquema, output_config={'effort': 'medium'},
                betas=['server-side-fallback-2026-07-01'], fallbacks='default')
        except ValidationError as exc:
            raise IANoDisponible('La IA devolvió una respuesta incompleta.') from exc
        except Exception as exc:
            # Sin el detalle del proveedor: puede incluir datos del CV. El SDK ya reintenta los errores temporales.
            raise IANoDisponible(f'No se pudo consultar la IA ({type(exc).__name__}).') from exc
        if r.stop_reason != 'end_turn' or r.parsed_output is None:
            raise IANoDisponible(f'La IA no completó la respuesta ({r.stop_reason}).')
        return r.parsed_output
