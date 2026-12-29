from typing import Annotated

from fastapi import APIRouter, Depends, File, UploadFile
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.db import get_db
from app.modules.auth_tenant.models import User
from app.modules.auth_tenant.security import require
from app.modules.cv.schemas import LecturaOut
from app.modules.cv.service import leer_cv

router = APIRouter(prefix='/cv', tags=['Lectura de CV'], responses={
    401: {'description': 'Sesión inválida'}, 403: {'description': 'Sin permiso'},
    413: {'description': 'El archivo pesa más de 5 MB'},
    422: {'description': 'El archivo no es un PDF o DOCX válido'}})


@router.post('/lectura', response_model=LecturaOut, summary='Leer un CV (PDF o DOCX) sin guardarlo (GDH)')
def lectura(cv: Annotated[UploadFile, File(description='PDF o DOCX, máximo 5 MB')],
            db: Annotated[Session, Depends(get_db)], actor: Annotated[User, Depends(require('recruitment.review'))]):
    # La autenticación bloquea la fila de la empresa: se libera antes de leer, que puede tardar si usa IA.
    db.rollback()
    return leer_cv(cv.file.read(settings.import_max_bytes + 1))
