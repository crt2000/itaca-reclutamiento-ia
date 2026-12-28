"""S7-1 / RN-CON-03: enlace público por canal, para medir de dónde llegan los candidatos (?f=)."""
from urllib.parse import urlencode, urlsplit
from uuid import UUID

from fastapi import HTTPException

from app.core.config import settings

# Valores de `f`. La postulación (S7-2) guarda este valor en `fuente` y los indicadores (S9-2) agrupan por él.
FUENTES = {
    'linkedin': 'LinkedIn',
    'facebook': 'Facebook',
    'instagram': 'Instagram',
    'whatsapp': 'WhatsApp',
    'bolsa': 'Bolsa de trabajo',
    'correo': 'Correo',
}
APP_LOCAL = 'http://localhost:8080'  # solo con DEMO_MODE=true


def url_app() -> str:
    url = settings.app_public_url.strip().rstrip('/')
    if not url and settings.demo_mode:
        return APP_LOCAL
    partes = urlsplit(url)
    if partes.scheme not in ('http', 'https') or not partes.netloc or partes.query or partes.fragment:
        # Mejor fallar que publicar un enlace roto en redes.
        raise HTTPException(503, 'Configura APP_PUBLIC_URL con la dirección pública de la app.')
    return url


def enlace(conv_id: UUID, fuente: str) -> str:
    """Formato que abre la app del postulante (docs/postulacion, S7-3)."""
    return f"{url_app()}/?{urlencode({'convocatoria': str(conv_id), 'f': fuente})}"


def enlaces(conv_id: UUID) -> list[dict]:
    return [{'fuente': f, 'nombre': nombre, 'url': enlace(conv_id, f)} for f, nombre in FUENTES.items()]
