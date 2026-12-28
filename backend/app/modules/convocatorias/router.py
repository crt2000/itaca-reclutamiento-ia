from typing import Annotated
from uuid import UUID

from fastapi import APIRouter, Body, Depends, HTTPException, Response
from sqlalchemy.orm import Session

from app.core.db import get_db
from app.core.pagination import Page, PageParams
from app.modules.auth_tenant.models import User
from app.modules.auth_tenant.rbac import has_permission
from app.modules.auth_tenant.schemas import AuditOut
from app.modules.auth_tenant.security import get_current_user, require
from app.modules.convocatorias import schemas as s, service as svc

router = APIRouter(prefix='/convocatorias', tags=['Convocatorias'], responses={
    401: {'description': 'Sesión inválida'}, 403: {'description': 'Sin permiso'},
    404: {'description': 'Registro no encontrado en el ámbito autorizado'},
    409: {'description': 'Estado o perfil en conflicto'},
    422: {'description': 'Datos inválidos'}})
Db = Annotated[Session, Depends(get_db)]
# Se reutilizan los permisos de S6-N1: GDH revisa solicitudes y gestiona sus convocatorias.
Gdh = Annotated[User, Depends(require('recruitment.review'))]


def reader(db: Db, actor: Annotated[User, Depends(get_current_user)]) -> User:
    if not has_permission(db, actor.rol, 'recruitment.read'):
        raise HTTPException(403, 'No tienes permiso para consultar convocatorias.')
    return actor


Reader = Annotated[User, Depends(reader)]


@router.post('', status_code=201, response_model=s.ConvocatoriaOut, summary='Generar convocatoria en borrador desde una solicitud aprobada (GDH)')
def crear(db: Db, actor: Gdh, data: Annotated[s.Crear, Body(openapi_examples={'generar': {'summary': 'Generar desde solicitud aprobada', 'value': {'requerimiento_id': '3f2b8c1e-0000-4000-8000-000000000001'}}})]):
    return svc.create(db, actor, data)


@router.get('', response_model=Page[s.ConvocatoriaOut], summary='Listar convocatorias visibles')
def listar(db: Db, actor: Reader, page: Annotated[PageParams, Depends()], estado: s.Estado | None = None, requerimiento_id: UUID | None = None):
    return svc.list_rows(db, actor, page, estado, requerimiento_id)


@router.get('/{conv_id}', response_model=s.ConvocatoriaOut, summary='Consultar convocatoria y estado del perfil')
def detalle(conv_id: UUID, db: Db, actor: Reader):
    return svc.output(db, svc.get(db, actor, conv_id))


@router.patch('/{conv_id}', response_model=s.ConvocatoriaOut, summary='Editar textos en borrador o en revisión (GDH)')
def editar(conv_id: UUID, data: s.Editar, db: Db, actor: Gdh):
    return svc.edit(db, actor, conv_id, data)


@router.post('/{conv_id}/regenerar', response_model=s.ConvocatoriaOut, summary='Volver a generar los textos de un borrador (GDH)')
def regenerar(conv_id: UUID, db: Db, actor: Gdh):
    return svc.regenerate(db, actor, conv_id)


@router.post('/{conv_id}/enviar-revision', response_model=s.ConvocatoriaOut, summary='Pasar de borrador a en revisión (GDH)')
def enviar_revision(conv_id: UUID, db: Db, actor: Gdh):
    return svc.send_to_review(db, actor, conv_id)


@router.post('/{conv_id}/devolver', response_model=s.ConvocatoriaOut, summary='Devolver a borrador con comentario (GDH)')
def devolver(conv_id: UUID, db: Db, actor: Gdh, data: s.Devolver):
    return svc.return_to_draft(db, actor, conv_id, data.comentario_revision)


@router.post('/{conv_id}/publicar', response_model=s.ConvocatoriaOut, summary='Publicar convocatoria revisada (GDH)')
def publicar(conv_id: UUID, db: Db, actor: Gdh, data: s.Publicar | None = None):
    return svc.publish(db, actor, conv_id, data.perfil_revisado if data else False)


@router.post('/{conv_id}/cerrar', response_model=s.ConvocatoriaOut, summary='Cerrar convocatoria publicada: deja de recibir postulaciones (GDH)')
def cerrar(conv_id: UUID, db: Db, actor: Gdh):
    return svc.close(db, actor, conv_id)


@router.get('/{conv_id}/enlaces', response_model=s.EnlacesOut, summary='Enlaces públicos por canal (?f=) de una convocatoria publicada')
def enlaces(conv_id: UUID, db: Db, actor: Reader):
    return svc.links(db, actor, conv_id)


@router.get('/{conv_id}/pieza', response_class=Response, summary='Pieza gráfica PNG con el logo y color de la empresa',
            responses={200: {'content': {'image/png': {}}, 'description': 'Imagen PNG'}})
def pieza(conv_id: UUID, db: Db, actor: Reader, formato: s.FormatoPieza = 'cuadrada'):
    return Response(svc.artwork(db, actor, conv_id, formato), media_type='image/png', headers={
        'Content-Disposition': f'inline; filename="convocatoria_{conv_id}_{formato}.png"', 'Cache-Control': 'no-store'})


@router.get('/{conv_id}/historial', response_model=Page[AuditOut], summary='Historial de cambios de la convocatoria')
def historial(conv_id: UUID, db: Db, actor: Reader, page: Annotated[PageParams, Depends()]):
    return svc.history(db, actor, conv_id, page)
