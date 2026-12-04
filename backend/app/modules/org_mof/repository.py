"""Acceso a datos. TODA consulta filtra por tenant_id: un id de otra empresa
se comporta exactamente igual que un id inexistente (404), sin revelar nada."""
import uuid

from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.modules.org_mof.models import Area, ProcesoMapro, Puesto, PuestoMOF, PuestoProceso


def get_area(db: Session, tenant_id: uuid.UUID, area_id: int) -> Area | None:
    return db.scalar(select(Area).where(Area.tenant_id == tenant_id, Area.id == area_id))


def get_puesto(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> Puesto | None:
    return db.scalar(select(Puesto).where(Puesto.tenant_id == tenant_id, Puesto.id == puesto_id))


def get_proceso(db: Session, tenant_id: uuid.UUID, proceso_id: int) -> ProcesoMapro | None:
    return db.scalar(
        select(ProcesoMapro).where(ProcesoMapro.tenant_id == tenant_id, ProcesoMapro.id == proceso_id)
    )


def get_mof(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> PuestoMOF | None:
    return db.scalar(select(PuestoMOF).where(PuestoMOF.tenant_id == tenant_id, PuestoMOF.puesto_id == puesto_id))


def area_codigo_existe(db: Session, tenant_id: uuid.UUID, codigo: str, excluir_id: int | None = None) -> bool:
    stmt = select(Area.id).where(Area.tenant_id == tenant_id, func.lower(Area.codigo) == codigo.lower())
    if excluir_id:
        stmt = stmt.where(Area.id != excluir_id)
    return db.scalar(stmt) is not None


def area_nombre_hermano_existe(
    db: Session, tenant_id: uuid.UUID, nombre: str, padre_id: int | None, excluir_id: int | None = None
) -> bool:
    stmt = select(Area.id).where(
        Area.tenant_id == tenant_id,
        func.lower(Area.nombre) == nombre.lower(),
        Area.area_padre_id.is_(None) if padre_id is None else Area.area_padre_id == padre_id,
    )
    if excluir_id:
        stmt = stmt.where(Area.id != excluir_id)
    return db.scalar(stmt) is not None


def puesto_codigo_existe(db: Session, tenant_id: uuid.UUID, codigo: str, excluir_id: int | None = None) -> bool:
    stmt = select(Puesto.id).where(Puesto.tenant_id == tenant_id, func.lower(Puesto.codigo) == codigo.lower())
    if excluir_id:
        stmt = stmt.where(Puesto.id != excluir_id)
    return db.scalar(stmt) is not None


def proceso_codigo_existe(db: Session, tenant_id: uuid.UUID, codigo: str, excluir_id: int | None = None) -> bool:
    stmt = select(ProcesoMapro.id).where(
        ProcesoMapro.tenant_id == tenant_id, func.lower(ProcesoMapro.codigo) == codigo.lower()
    )
    if excluir_id:
        stmt = stmt.where(ProcesoMapro.id != excluir_id)
    return db.scalar(stmt) is not None


def mapa_padres_areas(db: Session, tenant_id: uuid.UUID) -> dict[int, int | None]:
    return dict(db.execute(select(Area.id, Area.area_padre_id).where(Area.tenant_id == tenant_id)).all())


def mapa_jefes_puestos(db: Session, tenant_id: uuid.UUID) -> dict[int, int | None]:
    return dict(db.execute(select(Puesto.id, Puesto.reporta_a_puesto_id).where(Puesto.tenant_id == tenant_id)).all())


def procesos_de_puesto(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> list[dict]:
    rows = db.execute(
        select(PuestoProceso.proceso_id, ProcesoMapro.codigo, ProcesoMapro.nombre, PuestoProceso.rol)
        .join(
            ProcesoMapro,
            (ProcesoMapro.id == PuestoProceso.proceso_id) & (ProcesoMapro.tenant_id == PuestoProceso.tenant_id),
        )
        .where(PuestoProceso.tenant_id == tenant_id, PuestoProceso.puesto_id == puesto_id)
        .order_by(ProcesoMapro.codigo)
    ).all()
    return [{"proceso_id": r[0], "codigo": r[1], "nombre": r[2], "rol": r[3]} for r in rows]
