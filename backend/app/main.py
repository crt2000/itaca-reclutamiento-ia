from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.core.errors import register_error_handlers
from app.modules.org_mof.router import router as org_mof_router
from app.modules.org_mof.router_importacion import router as org_importacion_router

app = FastAPI(
    title=settings.app_name,
    version="0.1.0",
    description=(
        "API del HUB Ítaca. Módulo `org_mof`: áreas, puestos, ficha MOF, procesos MAPRO, "
        "importación/exportación Excel/CSV.\n\n"
        "**Empresa (tenant):** mientras no esté el login JWT se usa un tenant de prueba fijo. "
        "En desarrollo se puede enviar el header `X-Tenant-ID` para simular otra empresa."
    ),
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # Ajustar a los orígenes reales del frontend antes de producción
    allow_methods=["*"],
    allow_headers=["*"],
)

register_error_handlers(app)

# Cada módulo registra su router aquí (auth_tenant, org_mof, ...)
app.include_router(org_mof_router, prefix=settings.api_prefix)
app.include_router(org_importacion_router, prefix=settings.api_prefix)


@app.get("/health", tags=["Sistema"])
def health():
    return {"status": "ok"}
