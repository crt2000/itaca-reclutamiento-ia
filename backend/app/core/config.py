import uuid

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_name: str = "HUB Ítaca API"
    api_prefix: str = "/api/v1"

    database_url: str = "sqlite:///./itaca_dev.db"

    # Mientras no esté el módulo auth_tenant (JWT), todas las peticiones usan este tenant.
    dev_tenant_id: uuid.UUID = uuid.UUID("11111111-1111-1111-1111-111111111111")
    # Solo desarrollo: permite enviar X-Tenant-ID para probar el aislamiento entre empresas.
    # En producción debe ser false: el tenant sale SIEMPRE del token.
    allow_tenant_header: bool = True

    # Importación
    import_max_bytes: int = 5 * 1024 * 1024
    import_max_rows: int = 5000


settings = Settings()
