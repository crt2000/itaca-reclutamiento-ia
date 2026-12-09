"""Errores de negocio con formato normalizado:

{"error": {"codigo": "...", "mensaje": "...", "detalles": [...]}}
"""
from fastapi import FastAPI, Request
from fastapi.encoders import jsonable_encoder
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from starlette.exceptions import HTTPException as StarletteHTTPException


class AppError(Exception):
    status_code = 400
    codigo = "error"

    def __init__(self, mensaje: str, detalles: list | None = None):
        super().__init__(mensaje)
        self.mensaje = mensaje
        self.detalles = detalles or []


class NotFound(AppError):
    status_code = 404
    codigo = "no_encontrado"


class Conflict(AppError):
    status_code = 409
    codigo = "conflicto"


class BusinessRule(AppError):
    status_code = 422
    codigo = "regla_de_negocio"


def _body(codigo: str, mensaje: str, detalles: list | None = None) -> dict:
    return {"error": {"codigo": codigo, "mensaje": mensaje, "detalles": detalles or []}}


def register_error_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError):
        return JSONResponse(status_code=exc.status_code, content=jsonable_encoder(_body(exc.codigo, exc.mensaje, exc.detalles)))

    @app.exception_handler(RequestValidationError)
    async def _validation(_: Request, exc: RequestValidationError):
        detalles = [
            {"campo": ".".join(str(p) for p in e["loc"] if p != "body"), "motivo": e["msg"]}
            for e in exc.errors()
        ]
        return JSONResponse(status_code=422, content=_body("validacion", "Datos inválidos", detalles))

    @app.exception_handler(StarletteHTTPException)
    async def _http(_: Request, exc: StarletteHTTPException):
        return JSONResponse(status_code=exc.status_code, headers=exc.headers, content=_body("http_error", str(exc.detail)))
