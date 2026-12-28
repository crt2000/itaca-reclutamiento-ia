import uuid
from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_name: str = "HUB Ítaca API"
    api_prefix: str = "/api/v1"

    database_url: str = "sqlite:///./itaca_dev.db"

    # Tenant de desarrollo para los scripts seed; nunca para autorización HTTP.
    dev_tenant_id: uuid.UUID = uuid.UUID("11111111-1111-1111-1111-111111111111")
    # Compatibilidad de configuración antigua: ya no se utiliza en rutas HTTP.
    allow_tenant_header: bool = False

    jwt_secret: str = ""
    jwt_access_seconds: int = 900
    jwt_refresh_seconds: int = 604800
    jwt_issuer: str = "hub-itaca"
    jwt_audience: str = "hub-itaca-api"
    demo_mode: bool = False
    # Orígenes exactos adicionales (JSON en .env). Loopback dinámico solo en demo.
    cors_origins: list[str] = []
    redis_url: str = "redis://127.0.0.1:6380/0"
    smtp_host: str = ""
    smtp_port: int = 587
    smtp_user: str = ""
    smtp_password: str = ""
    smtp_from: str = ""

    # Importación
    import_max_bytes: int = 5 * 1024 * 1024
    import_max_rows: int = 5000

    # IA (S8-1). "reglas" no envía datos fuera del sistema.
    ia_proveedor: Literal["reglas", "claude"] = "reglas"
    ia_modelo: str = "claude-opus-5-6"
    anthropic_api_key: str = ""


settings = Settings()
