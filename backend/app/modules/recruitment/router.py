from uuid import UUID
from typing import Annotated
from fastapi import APIRouter, Body, Depends, HTTPException, Query
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.pagination import Page, PageParams
from app.modules.auth_tenant.models import User
from app.modules.auth_tenant.schemas import AuditOut
from app.modules.auth_tenant.security import get_current_user, require
from app.modules.auth_tenant.rbac import has_permission
from app.modules.recruitment import schemas as s, service as svc

router = APIRouter(prefix='/requerimientos', tags=['Solicitudes de personal'], responses={
    401: {'description': 'Sesión inválida'}, 403: {'description': 'Sin permiso'},
    404: {'description': 'Registro no encontrado en el ámbito autorizado'},
    409: {'description': 'Estado, perfil u organigrama en conflicto'},
    422: {'description': 'Datos inválidos o regla de negocio incumplida'}})
Db = Annotated[Session, Depends(get_db)]
Manager = Annotated[User, Depends(require('recruitment.request'))]
Reviewer = Annotated[User, Depends(require('recruitment.review'))]


def reader(db: Db, actor: Annotated[User, Depends(get_current_user)]) -> User:
    if not has_permission(db, actor.rol, 'recruitment.read'):
        raise HTTPException(403, 'No tienes permiso para consultar solicitudes.')
    return actor


Reader = Annotated[User, Depends(reader)]


@router.post('', status_code=201, response_model=s.RequerimientoOut, summary='Crear solicitud en borrador (gerente)')
def crear(db: Db, actor: Manager, data: Annotated[s.Crear, Body(openapi_examples={'solicitud': {'summary': 'Ejemplo de solicitud', 'value': {'puesto_id': 6, 'motivo': 'Reemplazo por incremento de carga operativa.', 'cantidad': 1, 'fecha_requerida': '2027-02-01', 'perfil_version': 1}}})]):
    return svc.create(db, actor, data)


@router.get('', response_model=Page[s.RequerimientoOut], summary='Listar solicitudes visibles y filtrar bandeja')
def listar(db: Db, actor: Reader, page: Annotated[PageParams, Depends()], estado: s.Estado | None = None, mias: bool = False, puesto_id: int | None = Query(None, gt=0)):
    return svc.list_rows(db, actor, page, estado, mias, puesto_id)


@router.get('/{req_id}', response_model=s.RequerimientoOut, summary='Consultar solicitud y versión del perfil')
def detalle(req_id: UUID, db: Db, actor: Reader):
    return svc.output(db, svc.get(db, actor, req_id))


@router.patch('/{req_id}', response_model=s.RequerimientoOut, summary='Editar borrador o corregir solicitud observada')
def editar(req_id: UUID, data: s.Editar, db: Db, actor: Manager):
    return svc.edit(db, actor, req_id, data)


@router.post('/{req_id}/enviar', response_model=s.RequerimientoOut, summary='Enviar o reenviar solicitud a GDH')
def enviar(req_id: UUID, db: Db, actor: Manager):
    return svc.send(db, actor, req_id)


@router.post('/{req_id}/aprobar', response_model=s.RequerimientoOut, summary='Aprobar solicitud enviada (GDH)')
def aprobar(req_id: UUID, db: Db, actor: Reviewer, data: s.Aprobar | None = None):
    return svc.review(db, actor, req_id, 'aprobada', data.comentario_gdh if data else None)


@router.post('/{req_id}/observar', response_model=s.RequerimientoOut, summary='Observar solicitud enviada con comentario obligatorio (GDH)')
def observar(req_id: UUID, db: Db, actor: Reviewer, data: Annotated[s.Observar, Body(openapi_examples={'observacion': {'value': {'comentario_gdh': 'Precisar la duración de la contratación.'}}})]):
    return svc.review(db, actor, req_id, 'observada', data.comentario_gdh)


@router.post('/{req_id}/cancelar', response_model=s.RequerimientoOut, summary='Cancelar borrador o solicitud enviada (gerente)')
def cancelar(req_id: UUID, db: Db, actor: Manager):
    return svc.cancel(db, actor, req_id)


@router.get('/{req_id}/historial', response_model=Page[AuditOut], summary='Historial de cambios de la solicitud')
def historial(req_id: UUID, db: Db, actor: Reader, page: Annotated[PageParams, Depends()]):
    return svc.history(db, actor, req_id, page)
