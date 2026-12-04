import uuid

from fastapi import APIRouter, Depends, Query, Response, status
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.pagination import Page, PageParams
from app.core.tenant import get_tenant_id
from app.modules.org_mof import service
from app.modules.org_mof.schemas import (
    AreaCreate,
    AreaOut,
    AreaUpdate,
    EstadoPuesto,
    MOFIn,
    MOFOut,
    NodoArea,
    ProcesoCreate,
    ProcesoOut,
    ProcesoUpdate,
    ProcesoVinculadoOut,
    ProcesoVinculo,
    PuestoCreate,
    PuestoDetalle,
    PuestoResumen,
    PuestoUpdate,
    TipoArea,
)

ERRORES = {
    404: {"description": "No existe (o pertenece a otra empresa)"},
    409: {"description": "Conflicto: código duplicado o registro con dependencias"},
    422: {"description": "Datos inválidos o regla de negocio incumplida"},
}

router = APIRouter(prefix="/org", responses=ERRORES)

Db = Depends(get_db)
Tenant = Depends(get_tenant_id)


# ------------------------------------------------------------------ Áreas
@router.get("/areas", response_model=Page[AreaOut], tags=["Áreas"], summary="Listar áreas")
def listar_areas(
    q: str | None = Query(None, description="Busca en nombre o código"),
    tipo: TipoArea | None = None,
    area_padre_id: int | None = Query(None, description="Solo hijas directas de esta área"),
    solo_raiz: bool = Query(False, description="Solo áreas sin padre (unidades de negocio)"),
    page: PageParams = Depends(),
    db: Session = Db,
    tenant_id: uuid.UUID = Tenant,
):
    return service.listar_areas(db, tenant_id, page, q, tipo, area_padre_id, solo_raiz)


@router.post("/areas", response_model=AreaOut, status_code=status.HTTP_201_CREATED, tags=["Áreas"], summary="Crear área")
def crear_area(data: AreaCreate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.crear_area(db, tenant_id, data)


@router.get("/areas/{area_id}", response_model=AreaOut, tags=["Áreas"], summary="Obtener área")
def obtener_area(area_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.obtener_area(db, tenant_id, area_id)


@router.patch("/areas/{area_id}", response_model=AreaOut, tags=["Áreas"], summary="Editar área (parcial)")
def actualizar_area(area_id: int, data: AreaUpdate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.actualizar_area(db, tenant_id, area_id, data)


@router.delete("/areas/{area_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["Áreas"], summary="Eliminar área")
def eliminar_area(area_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    service.eliminar_area(db, tenant_id, area_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ------------------------------------------------------------------ Puestos
@router.get("/puestos", response_model=Page[PuestoResumen], tags=["Puestos"], summary="Listar puestos")
def listar_puestos(
    q: str | None = Query(None, description="Busca en nombre o código"),
    area_id: int | None = Query(None, description="Filtrar por área o unidad de negocio"),
    incluir_subareas: bool = Query(False, description="Con area_id: incluye los puestos de sus subáreas"),
    estado: EstadoPuesto | None = None,
    reporta_a_puesto_id: int | None = None,
    page: PageParams = Depends(),
    db: Session = Db,
    tenant_id: uuid.UUID = Tenant,
):
    return service.listar_puestos(db, tenant_id, page, q, area_id, incluir_subareas, estado, reporta_a_puesto_id)


@router.post(
    "/puestos",
    response_model=PuestoDetalle,
    status_code=status.HTTP_201_CREATED,
    tags=["Puestos"],
    summary="Crear puesto (opcionalmente con su ficha MOF y procesos)",
)
def crear_puesto(data: PuestoCreate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.crear_puesto(db, tenant_id, data)


@router.get("/puestos/{puesto_id}", response_model=PuestoDetalle, tags=["Puestos"], summary="Detalle del puesto")
def obtener_puesto(puesto_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.detalle_puesto(db, tenant_id, puesto_id)


@router.patch("/puestos/{puesto_id}", response_model=PuestoDetalle, tags=["Puestos"], summary="Editar puesto (parcial)")
def actualizar_puesto(puesto_id: int, data: PuestoUpdate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.actualizar_puesto(db, tenant_id, puesto_id, data)


@router.delete(
    "/puestos/{puesto_id}", status_code=status.HTTP_204_NO_CONTENT, tags=["Puestos"], summary="Eliminar puesto"
)
def eliminar_puesto(puesto_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    service.eliminar_puesto(db, tenant_id, puesto_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


@router.get("/puestos/{puesto_id}/mof", response_model=MOFOut, tags=["Ficha MOF"], summary="Obtener ficha MOF")
def obtener_mof(puesto_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.obtener_mof(db, tenant_id, puesto_id)


@router.put(
    "/puestos/{puesto_id}/mof",
    response_model=MOFOut,
    tags=["Ficha MOF"],
    summary="Crear o reemplazar la ficha MOF (sube la versión)",
)
def guardar_mof(puesto_id: int, data: MOFIn, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.guardar_mof(db, tenant_id, puesto_id, data)


@router.get(
    "/puestos/{puesto_id}/procesos",
    response_model=list[ProcesoVinculadoOut],
    tags=["Procesos MAPRO"],
    summary="Procesos MAPRO del puesto",
)
def procesos_del_puesto(puesto_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.detalle_puesto(db, tenant_id, puesto_id)["procesos"]


@router.put(
    "/puestos/{puesto_id}/procesos",
    response_model=list[ProcesoVinculadoOut],
    tags=["Procesos MAPRO"],
    summary="Reemplazar los procesos MAPRO vinculados al puesto",
)
def reemplazar_procesos(
    puesto_id: int, data: list[ProcesoVinculo], db: Session = Db, tenant_id: uuid.UUID = Tenant
):
    return service.reemplazar_procesos(db, tenant_id, puesto_id, data)


# ------------------------------------------------------------------ Procesos MAPRO
@router.get("/procesos", response_model=Page[ProcesoOut], tags=["Procesos MAPRO"], summary="Listar procesos")
def listar_procesos(
    q: str | None = None, page: PageParams = Depends(), db: Session = Db, tenant_id: uuid.UUID = Tenant
):
    return service.listar_procesos(db, tenant_id, page, q)


@router.post(
    "/procesos",
    response_model=ProcesoOut,
    status_code=status.HTTP_201_CREATED,
    tags=["Procesos MAPRO"],
    summary="Crear proceso",
)
def crear_proceso(data: ProcesoCreate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.crear_proceso(db, tenant_id, data)


@router.get("/procesos/{proceso_id}", response_model=ProcesoOut, tags=["Procesos MAPRO"], summary="Obtener proceso")
def obtener_proceso(proceso_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.obtener_proceso(db, tenant_id, proceso_id)


@router.patch("/procesos/{proceso_id}", response_model=ProcesoOut, tags=["Procesos MAPRO"], summary="Editar proceso")
def actualizar_proceso(proceso_id: int, data: ProcesoUpdate, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.actualizar_proceso(db, tenant_id, proceso_id, data)


@router.delete(
    "/procesos/{proceso_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Procesos MAPRO"],
    summary="Eliminar proceso",
)
def eliminar_proceso(proceso_id: int, db: Session = Db, tenant_id: uuid.UUID = Tenant):
    service.eliminar_proceso(db, tenant_id, proceso_id)
    return Response(status_code=status.HTTP_204_NO_CONTENT)


# ------------------------------------------------------------------ Organigrama
@router.get(
    "/organigrama",
    response_model=list[NodoArea],
    tags=["Organigrama"],
    summary="Árbol de áreas con sus puestos (solo lectura, para el visualizador)",
)
def obtener_organigrama(db: Session = Db, tenant_id: uuid.UUID = Tenant):
    return service.organigrama(db, tenant_id)
