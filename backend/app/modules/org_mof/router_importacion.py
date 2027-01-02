import uuid
from datetime import date
from typing import Literal

from fastapi import APIRouter, Depends, File, Query, Response, UploadFile, status
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.db import get_db
from app.core.tenant import get_tenant_id, get_user_id, org_access
from app.modules.org_mof import import_export as ie, import_word
from app.modules.org_mof.schemas import LoteOut

router = APIRouter(prefix="/org", tags=["Importación y exportación"], dependencies=[Depends(org_access)])

MIME = {
    "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    "csv": "text/csv; charset=utf-8",
    "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
}
ARCHIVO = {200: {"content": {MIME["xlsx"]: {}, "text/csv": {}}, "description": "Archivo para descargar"}}
PLANTILLA = {200: {"content": {MIME["xlsx"]: {}, "text/csv": {}, MIME["docx"]: {}}, "description": "Plantilla para descargar"}}


def _descarga(contenido: bytes, formato: str, nombre: str) -> Response:
    return Response(
        content=contenido,
        media_type=MIME[formato],
        headers={"Content-Disposition": f'attachment; filename="{nombre}.{formato}"'},
    )


@router.get(
    "/importacion/plantilla",
    summary="Descargar la plantilla oficial de importación (Excel/CSV del organigrama o Word de un perfil de puesto)",
    response_class=Response,
    responses=PLANTILLA,
)
def descargar_plantilla(formato: Literal["xlsx", "csv", "docx"] = "xlsx"):
    if formato == "docx":
        return _descarga(import_word.plantilla_docx(), formato, "plantilla_perfil_puesto")
    contenido = ie.plantilla_xlsx() if formato == "xlsx" else ie.plantilla_csv()
    return _descarga(contenido, formato, "plantilla_organigrama")


@router.post(
    "/importacion/vista-previa",
    response_model=LoteOut,
    status_code=status.HTTP_201_CREATED,
    summary="Subir Excel/CSV o un perfil de puesto en Word (.docx) y obtener la vista previa con errores (no guarda nada)",
    responses={422: {"description": "Archivo ilegible, formato no soportado o sin columnas obligatorias"}},
)
async def vista_previa(
    archivo: UploadFile = File(..., description=".xlsx o .csv con las columnas de la plantilla, o .docx con un perfil de puesto"),
    db: Session = Depends(get_db),
    tenant_id: uuid.UUID = Depends(get_tenant_id),
    usuario: str | None = Depends(get_user_id),
):
    contenido = await archivo.read(settings.import_max_bytes + 1)
    return ie.crear_vista_previa(db, tenant_id, archivo.filename or "archivo", contenido, usuario)


@router.get("/importacion/{lote_id}", response_model=LoteOut, summary="Consultar un lote de importación")
def obtener_lote(lote_id: uuid.UUID, db: Session = Depends(get_db), tenant_id: uuid.UUID = Depends(get_tenant_id)):
    return ie.obtener_lote(db, tenant_id, lote_id)


@router.post(
    "/importacion/{lote_id}/confirmar",
    response_model=LoteOut,
    summary="Confirmar la carga: se aplica todo o nada",
    responses={
        409: {"description": "El lote ya fue confirmado"},
        422: {"description": "El lote tiene errores; no se guardó nada"},
    },
)
def confirmar(lote_id: uuid.UUID, db: Session = Depends(get_db), tenant_id: uuid.UUID = Depends(get_tenant_id)):
    return ie.confirmar_lote(db, tenant_id, lote_id)


@router.get(
    "/exportacion",
    summary="Exportar el organigrama actual (mismas columnas que la plantilla)",
    response_class=Response,
    responses=ARCHIVO,
)
def exportar(
    formato: Literal["xlsx", "csv"] = Query("xlsx"),
    db: Session = Depends(get_db),
    tenant_id: uuid.UUID = Depends(get_tenant_id),
):
    filas = ie.filas_exportacion(db, tenant_id)
    contenido = ie.a_xlsx(filas) if formato == "xlsx" else ie.a_csv(filas)
    return _descarga(contenido, formato, f"organigrama_{date.today().isoformat()}")
