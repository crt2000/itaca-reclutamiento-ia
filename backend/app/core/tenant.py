"""Contexto de empresa (tenant) de la petición.

PUNTO DE INTEGRACIÓN CON auth_tenant (Diego):
cuando exista el middleware JWT, reemplazar el cuerpo de `get_tenant_id` por la
lectura del `tenant_id` del token (y `get_user_id` por el `user_id`). Ningún
router ni servicio de org_mof lee el tenant de otro lugar, así que es el único
cambio necesario.
"""
import uuid

from fastapi import Header, HTTPException, status

from app.core.config import settings


def get_tenant_id(x_tenant_id: str | None = Header(default=None, alias="X-Tenant-ID")) -> uuid.UUID:
    if x_tenant_id and settings.allow_tenant_header:
        try:
            return uuid.UUID(x_tenant_id)
        except ValueError:
            raise HTTPException(status.HTTP_400_BAD_REQUEST, "X-Tenant-ID no es un UUID válido")
    return settings.dev_tenant_id


def get_user_id() -> str | None:
    """Usuario autenticado. Devuelve None hasta que exista el JWT."""
    return None
