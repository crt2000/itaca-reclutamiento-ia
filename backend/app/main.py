from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from app.core.config import settings
from app.modules.auth_tenant.middleware import jwt_middleware
import app.modules.auth_tenant.scope  # registra defensa ORM
from app.modules.auth_tenant.router import router as auth_router
from app.core.errors import register_error_handlers
from app.modules.recruitment.router import router as recruitment_router
from app.modules.convocatorias.router import router as convocatorias_router
from app.modules.cv.router import router as cv_router
from app.modules.org_mof.router import router as org_mof_router
from app.modules.org_mof.router_importacion import router as org_importacion_router

# Flutter web asigna un puerto dinámico. No autorizar subdominios ni hosts externos.
LOCAL_ORIGIN = r"^https?://(?:localhost|127\.0\.0\.1|\[::1\])(?::[0-9]{1,5})?$"


def create_app() -> FastAPI:
    api = FastAPI(
        title=settings.app_name,
        version="0.1.0",
        description="API multiempresa del HUB Ítaca. Autenticación Bearer JWT y control de acceso RBAC.",
    )
    api.middleware("http")(jwt_middleware)
    if "*" in settings.cors_origins:
        raise ValueError("CORS_ORIGINS debe contener orígenes exactos, no '*'.")
    # CORS por fuera de JWT: OPTIONS no requiere token y los errores incluyen CORS.
    api.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_origin_regex=LOCAL_ORIGIN if settings.demo_mode else None,
        allow_methods=["GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept"],
        allow_credentials=False,
    )
    register_error_handlers(api)
    api.include_router(auth_router, prefix=settings.api_prefix)
    api.include_router(org_mof_router, prefix=settings.api_prefix)
    api.include_router(org_importacion_router, prefix=settings.api_prefix)
    api.include_router(recruitment_router, prefix=settings.api_prefix)
    api.include_router(convocatorias_router, prefix=settings.api_prefix)
    api.include_router(cv_router, prefix=settings.api_prefix)

    @api.get("/health", tags=["Sistema"])
    def health():
        return {"status": "ok"}

    return api


app = create_app()
