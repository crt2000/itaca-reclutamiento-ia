from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.modules.auth_tenant.middleware import jwt_middleware
import app.modules.auth_tenant.scope  # registra defensa ORM
from app.modules.auth_tenant.router import router as auth_router
from app.core.errors import register_error_handlers
from app.modules.org_mof.router import router as org_mof_router
from app.modules.org_mof.router_importacion import router as org_importacion_router

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description="API multiempresa del HUB Ítaca. Autenticación Bearer JWT y control de acceso RBAC.",
)

app.middleware("http")(jwt_middleware)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Ajustar a los orígenes reales del frontend antes de producción
    allow_methods=["*"],
    allow_headers=["*"],
)

register_error_handlers(app)

# Cada módulo registra su router aquí (auth_tenant, org_mof, ...)
app.include_router(auth_router, prefix=settings.api_prefix)
app.include_router(org_mof_router, prefix=settings.api_prefix)
app.include_router(org_importacion_router, prefix=settings.api_prefix)


@app.get("/health", tags=["Sistema"])
def health():
    return {"status": "ok"}
