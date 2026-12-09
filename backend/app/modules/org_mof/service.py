"""Reglas de negocio de áreas, puestos, MOF y procesos MAPRO.

Toda creación, edición y eliminación pasa por las funciones de este archivo.
PUNTO DE INTEGRACIÓN con la auditoría (Diego, Sem. 5): registrar el cambio aquí,
justo antes de cada `db.commit()`.
"""
import math
import uuid

from sqlalchemy import exists, func, or_, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session, aliased

from app.core.errors import BusinessRule, Conflict, NotFound
from app.core.pagination import PageParams, paginate
from app.modules.org_mof import repository as repo
from app.modules.org_mof.models import Area, ProcesoMapro, Puesto, PuestoMOF, PuestoProceso
from app.modules.org_mof.schemas import (
    AreaCreate,
    AreaUpdate,
    MOFIn,
    ProcesoCreate,
    ProcesoUpdate,
    ProcesoVinculo,
    PuestoCreate,
    PuestoUpdate,
)

MAX_PROFUNDIDAD = 1000


def _commit(db: Session) -> None:
    try:
        from app.modules.auth_tenant.audit import before_commit
        before_commit(db)
        db.commit()
    except IntegrityError as exc:
        db.rollback()
        raise Conflict("El registro entra en conflicto con otro existente") from exc


def crea_ciclo(mapa_padres: dict[int, int | None], nodo_id: int, nuevo_padre_id: int | None) -> bool:
    """True si poner `nuevo_padre_id` como padre de `nodo_id` crea un ciclo."""
    actual, pasos = nuevo_padre_id, 0
    while actual is not None and pasos < MAX_PROFUNDIDAD:
        if actual == nodo_id:
            return True
        actual = mapa_padres.get(actual)
        pasos += 1
    return pasos >= MAX_PROFUNDIDAD


def descendientes(mapa_padres: dict[int, int | None], raiz_id: int) -> set[int]:
    hijos: dict[int | None, list[int]] = {}
    for nodo, padre in mapa_padres.items():
        hijos.setdefault(padre, []).append(nodo)
    resultado, pila = {raiz_id}, [raiz_id]
    while pila:
        for h in hijos.get(pila.pop(), []):
            if h not in resultado:
                resultado.add(h)
                pila.append(h)
    return resultado


# ================================================================== ÁREAS
def listar_areas(
    db: Session,
    tenant_id: uuid.UUID,
    params: PageParams,
    q: str | None = None,
    tipo: str | None = None,
    area_padre_id: int | None = None,
    solo_raiz: bool = False,
) -> dict:
    stmt = select(Area).where(Area.tenant_id == tenant_id)
    if "org_area_scope" in db.info:
        stmt = stmt.where(Area.id.in_(db.info["org_area_scope"]))
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(Area.nombre).like(like), func.lower(Area.codigo).like(like)))
    if tipo:
        stmt = stmt.where(Area.tipo == tipo)
    if area_padre_id is not None:
        stmt = stmt.where(Area.area_padre_id == area_padre_id)
    if solo_raiz:
        stmt = stmt.where(Area.area_padre_id.is_(None))
    return paginate(db, stmt.order_by(Area.nombre, Area.id), params)


def obtener_area(db: Session, tenant_id: uuid.UUID, area_id: int) -> Area:
    area = repo.get_area(db, tenant_id, area_id)
    if not area or ("org_area_scope" in db.info and area_id not in db.info["org_area_scope"]):
        raise NotFound(f"Área {area_id} no encontrada")
    return area


def crear_area(db: Session, tenant_id: uuid.UUID, data: AreaCreate) -> Area:
    if data.area_padre_id is not None and not repo.get_area(db, tenant_id, data.area_padre_id):
        raise BusinessRule("El área padre no existe", [{"campo": "area_padre_id", "motivo": "no existe"}])
    if data.codigo and repo.area_codigo_existe(db, tenant_id, data.codigo):
        raise Conflict(f"Ya existe un área con el código '{data.codigo}'")
    if repo.area_nombre_hermano_existe(db, tenant_id, data.nombre, data.area_padre_id):
        raise Conflict(f"Ya existe un área '{data.nombre}' en el mismo nivel")
    area = Area(tenant_id=tenant_id, **data.model_dump())
    db.add(area)
    _commit(db)
    return area


def actualizar_area(db: Session, tenant_id: uuid.UUID, area_id: int, data: AreaUpdate) -> Area:
    area = obtener_area(db, tenant_id, area_id)
    cambios = data.model_dump(exclude_unset=True)

    if "area_padre_id" in cambios:
        padre = cambios["area_padre_id"]
        if padre == area_id:
            raise BusinessRule("Un área no puede ser su propia área padre")
        if padre is not None:
            if not repo.get_area(db, tenant_id, padre):
                raise BusinessRule("El área padre no existe", [{"campo": "area_padre_id", "motivo": "no existe"}])
            if crea_ciclo(repo.mapa_padres_areas(db, tenant_id), area_id, padre):
                raise BusinessRule("El cambio crearía un ciclo en la jerarquía de áreas")
    if cambios.get("codigo") and repo.area_codigo_existe(db, tenant_id, cambios["codigo"], area_id):
        raise Conflict(f"Ya existe un área con el código '{cambios['codigo']}'")
    for campo in ("nombre", "tipo", "activo"):
        if campo in cambios and cambios[campo] is None:
            raise BusinessRule(f"El campo '{campo}' no puede ser nulo")

    nombre = cambios.get("nombre", area.nombre)
    padre = cambios.get("area_padre_id", area.area_padre_id)
    if repo.area_nombre_hermano_existe(db, tenant_id, nombre, padre, area_id):
        raise Conflict(f"Ya existe un área '{nombre}' en el mismo nivel")

    for k, v in cambios.items():
        setattr(area, k, v)
    _commit(db)
    return area


def eliminar_area(db: Session, tenant_id: uuid.UUID, area_id: int) -> None:
    area = obtener_area(db, tenant_id, area_id)
    n_sub = db.scalar(select(func.count()).where(Area.tenant_id == tenant_id, Area.area_padre_id == area_id))
    if n_sub:
        raise Conflict(f"No se puede eliminar: el área tiene {n_sub} subárea(s)")
    n_puestos = db.scalar(select(func.count()).where(Puesto.tenant_id == tenant_id, Puesto.area_id == area_id))
    if n_puestos:
        raise Conflict(f"No se puede eliminar: el área tiene {n_puestos} puesto(s)")
    db.delete(area)
    _commit(db)


# ================================================================== PUESTOS
def _guardar_mof(db: Session, tenant_id: uuid.UUID, puesto_id: int, data: MOFIn) -> PuestoMOF:
    mof = repo.get_mof(db, tenant_id, puesto_id)
    if mof is None:
        mof = PuestoMOF(tenant_id=tenant_id, puesto_id=puesto_id, version=1, **data.model_dump())
        db.add(mof)
    else:
        for k, v in data.model_dump().items():
            setattr(mof, k, v)
        mof.version += 1
    return mof


def _guardar_procesos(db: Session, tenant_id: uuid.UUID, puesto_id: int, vinculos: list[ProcesoVinculo]) -> None:
    ids = [v.proceso_id for v in vinculos]
    if len(ids) != len(set(ids)):
        raise BusinessRule("Hay procesos repetidos en la lista")
    for v in vinculos:
        if not repo.get_proceso(db, tenant_id, v.proceso_id):
            raise BusinessRule(
                f"El proceso {v.proceso_id} no existe", [{"campo": "procesos", "motivo": f"{v.proceso_id} no existe"}]
            )
    for actual in db.scalars(
        select(PuestoProceso).where(PuestoProceso.tenant_id == tenant_id, PuestoProceso.puesto_id == puesto_id)
    ):
        db.delete(actual)
    db.flush()
    for v in vinculos:
        db.add(PuestoProceso(tenant_id=tenant_id, puesto_id=puesto_id, proceso_id=v.proceso_id, rol=v.rol))


def _validar_jefe(db: Session, tenant_id: uuid.UUID, puesto_id: int | None, jefe_id: int | None) -> None:
    if jefe_id is None:
        return
    if puesto_id is not None and jefe_id == puesto_id:
        raise BusinessRule(
            "Un puesto no puede reportarse a sí mismo",
            [{"campo": "reporta_a_puesto_id", "motivo": "igual al propio puesto"}],
        )
    if not repo.get_puesto(db, tenant_id, jefe_id):
        raise BusinessRule(
            "El puesto al que reporta no existe", [{"campo": "reporta_a_puesto_id", "motivo": "no existe"}]
        )
    if puesto_id is not None and crea_ciclo(repo.mapa_jefes_puestos(db, tenant_id), puesto_id, jefe_id):
        raise BusinessRule(
            "El cambio crearía un ciclo en la línea de mando",
            [{"campo": "reporta_a_puesto_id", "motivo": "ciclo jerárquico"}],
        )


def _codigo_automatico(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> str:
    base = f"P{puesto_id:04d}"
    codigo, n = base, 1
    while repo.puesto_codigo_existe(db, tenant_id, codigo, puesto_id):
        n += 1
        codigo = f"{base}-{n}"
    return codigo


def crear_puesto(db: Session, tenant_id: uuid.UUID, data: PuestoCreate) -> dict:
    if not repo.get_area(db, tenant_id, data.area_id):
        raise BusinessRule("El área no existe", [{"campo": "area_id", "motivo": "no existe"}])
    _validar_jefe(db, tenant_id, None, data.reporta_a_puesto_id)
    if data.codigo and repo.puesto_codigo_existe(db, tenant_id, data.codigo):
        raise Conflict(f"Ya existe un puesto con el código '{data.codigo}'")

    puesto = Puesto(
        tenant_id=tenant_id,
        nombre=data.nombre,
        codigo=data.codigo or f"TMP-{uuid.uuid4().hex[:12]}",
        area_id=data.area_id,
        reporta_a_puesto_id=data.reporta_a_puesto_id,
        estado=data.estado,
    )
    db.add(puesto)
    db.flush()
    if not data.codigo:
        puesto.codigo = _codigo_automatico(db, tenant_id, puesto.id)
    if data.mof:
        _guardar_mof(db, tenant_id, puesto.id, data.mof)
    if data.procesos:
        _guardar_procesos(db, tenant_id, puesto.id, data.procesos)
    _commit(db)
    return detalle_puesto(db, tenant_id, puesto.id)


def actualizar_puesto(db: Session, tenant_id: uuid.UUID, puesto_id: int, data: PuestoUpdate) -> dict:
    puesto = repo.get_puesto(db, tenant_id, puesto_id)
    if not puesto:
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    cambios = data.model_dump(exclude_unset=True, exclude={"mof", "procesos"})

    for campo in ("nombre", "codigo", "area_id", "estado"):
        if campo in cambios and cambios[campo] is None:
            raise BusinessRule(f"El campo '{campo}' no puede ser nulo")
    if "area_id" in cambios and not repo.get_area(db, tenant_id, cambios["area_id"]):
        raise BusinessRule("El área no existe", [{"campo": "area_id", "motivo": "no existe"}])
    if "reporta_a_puesto_id" in cambios:
        _validar_jefe(db, tenant_id, puesto_id, cambios["reporta_a_puesto_id"])
    if cambios.get("codigo") and repo.puesto_codigo_existe(db, tenant_id, cambios["codigo"], puesto_id):
        raise Conflict(f"Ya existe un puesto con el código '{cambios['codigo']}'")

    for k, v in cambios.items():
        setattr(puesto, k, v)
    if "mof" in data.model_fields_set and data.mof is not None:
        _guardar_mof(db, tenant_id, puesto_id, data.mof)
    if data.procesos is not None:
        _guardar_procesos(db, tenant_id, puesto_id, data.procesos)
    _commit(db)
    return detalle_puesto(db, tenant_id, puesto_id)


def eliminar_puesto(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> None:
    puesto = repo.get_puesto(db, tenant_id, puesto_id)
    if not puesto:
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    subordinados = db.scalars(
        select(Puesto.codigo).where(Puesto.tenant_id == tenant_id, Puesto.reporta_a_puesto_id == puesto_id)
    ).all()
    if subordinados:
        raise Conflict(
            f"No se puede eliminar: {len(subordinados)} puesto(s) le reportan",
            [{"campo": "subordinados", "motivo": c} for c in subordinados],
        )
    for vinculo in db.scalars(
        select(PuestoProceso).where(PuestoProceso.tenant_id == tenant_id, PuestoProceso.puesto_id == puesto_id)
    ):
        db.delete(vinculo)
    mof = repo.get_mof(db, tenant_id, puesto_id)
    if mof:
        db.delete(mof)
    db.flush()
    db.delete(puesto)
    _commit(db)


def _select_puestos(tenant_id: uuid.UUID):
    jefe = aliased(Puesto)
    tiene_mof = exists().where(PuestoMOF.tenant_id == Puesto.tenant_id, PuestoMOF.puesto_id == Puesto.id)
    return (
        select(Puesto, Area.nombre, jefe.nombre, tiene_mof)
        .join(Area, (Area.id == Puesto.area_id) & (Area.tenant_id == Puesto.tenant_id))
        .outerjoin(jefe, (jefe.id == Puesto.reporta_a_puesto_id) & (jefe.tenant_id == Puesto.tenant_id))
        .where(Puesto.tenant_id == tenant_id)
    )


def _fila_a_resumen(row) -> dict:
    p, area_nombre, jefe_nombre, tiene_mof = row
    return {
        "id": p.id,
        "codigo": p.codigo,
        "nombre": p.nombre,
        "area_id": p.area_id,
        "area_nombre": area_nombre,
        "reporta_a_puesto_id": p.reporta_a_puesto_id,
        "reporta_a_nombre": jefe_nombre,
        "estado": p.estado,
        "tiene_mof": bool(tiene_mof),
        "created_at": p.created_at,
        "updated_at": p.updated_at,
    }


def listar_puestos(
    db: Session,
    tenant_id: uuid.UUID,
    params: PageParams,
    q: str | None = None,
    area_id: int | None = None,
    incluir_subareas: bool = False,
    estado: str | None = None,
    reporta_a_puesto_id: int | None = None,
) -> dict:
    stmt = _select_puestos(tenant_id)
    if "org_area_scope" in db.info:
        stmt = stmt.where(Puesto.area_id.in_(db.info["org_area_scope"]))
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(Puesto.nombre).like(like), func.lower(Puesto.codigo).like(like)))
    if area_id is not None:
        if incluir_subareas:
            ids = descendientes(repo.mapa_padres_areas(db, tenant_id), area_id)
            stmt = stmt.where(Puesto.area_id.in_(ids))
        else:
            stmt = stmt.where(Puesto.area_id == area_id)
    if estado:
        stmt = stmt.where(Puesto.estado == estado)
    if reporta_a_puesto_id is not None:
        stmt = stmt.where(Puesto.reporta_a_puesto_id == reporta_a_puesto_id)
    stmt = stmt.order_by(Puesto.nombre, Puesto.id)

    total = db.scalar(select(func.count()).select_from(stmt.order_by(None).subquery())) or 0
    rows = db.execute(stmt.offset((params.page - 1) * params.size).limit(params.size)).all()
    return {
        "items": [_fila_a_resumen(r) for r in rows],
        "total": total,
        "page": params.page,
        "size": params.size,
        "pages": math.ceil(total / params.size) if total else 0,
    }


def detalle_puesto(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> dict:
    stmt = _select_puestos(tenant_id).where(Puesto.id == puesto_id)
    if "org_area_scope" in db.info:
        stmt = stmt.where(Puesto.area_id.in_(db.info["org_area_scope"]))
    row = db.execute(stmt).first()
    if not row:
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    data = _fila_a_resumen(row)
    data["mof"] = repo.get_mof(db, tenant_id, puesto_id)
    data["procesos"] = repo.procesos_de_puesto(db, tenant_id, puesto_id)
    return data


# ----------------------------------------------------------------- MOF
def obtener_mof(db: Session, tenant_id: uuid.UUID, puesto_id: int) -> PuestoMOF:
    p = repo.get_puesto(db, tenant_id, puesto_id)
    if not p or ("org_area_scope" in db.info and p.area_id not in db.info["org_area_scope"]):
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    mof = repo.get_mof(db, tenant_id, puesto_id)
    if not mof:
        raise NotFound("El puesto todavía no tiene ficha MOF")
    return mof


def guardar_mof(db: Session, tenant_id: uuid.UUID, puesto_id: int, data: MOFIn) -> PuestoMOF:
    if not repo.get_puesto(db, tenant_id, puesto_id):
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    mof = _guardar_mof(db, tenant_id, puesto_id, data)
    _commit(db)
    return mof


def reemplazar_procesos(
    db: Session, tenant_id: uuid.UUID, puesto_id: int, vinculos: list[ProcesoVinculo]
) -> list[dict]:
    if not repo.get_puesto(db, tenant_id, puesto_id):
        raise NotFound(f"Puesto {puesto_id} no encontrado")
    _guardar_procesos(db, tenant_id, puesto_id, vinculos)
    _commit(db)
    return repo.procesos_de_puesto(db, tenant_id, puesto_id)


# ================================================================== PROCESOS MAPRO
def listar_procesos(db: Session, tenant_id: uuid.UUID, params: PageParams, q: str | None = None) -> dict:
    stmt = select(ProcesoMapro).where(ProcesoMapro.tenant_id == tenant_id)
    if q:
        like = f"%{q.strip().lower()}%"
        stmt = stmt.where(or_(func.lower(ProcesoMapro.nombre).like(like), func.lower(ProcesoMapro.codigo).like(like)))
    return paginate(db, stmt.order_by(ProcesoMapro.codigo), params)


def obtener_proceso(db: Session, tenant_id: uuid.UUID, proceso_id: int) -> ProcesoMapro:
    p = repo.get_proceso(db, tenant_id, proceso_id)
    if not p:
        raise NotFound(f"Proceso {proceso_id} no encontrado")
    return p


def crear_proceso(db: Session, tenant_id: uuid.UUID, data: ProcesoCreate) -> ProcesoMapro:
    if repo.proceso_codigo_existe(db, tenant_id, data.codigo):
        raise Conflict(f"Ya existe un proceso con el código '{data.codigo}'")
    p = ProcesoMapro(tenant_id=tenant_id, **data.model_dump())
    db.add(p)
    _commit(db)
    return p


def actualizar_proceso(db: Session, tenant_id: uuid.UUID, proceso_id: int, data: ProcesoUpdate) -> ProcesoMapro:
    p = obtener_proceso(db, tenant_id, proceso_id)
    cambios = data.model_dump(exclude_unset=True)
    for campo in ("codigo", "nombre"):
        if campo in cambios and cambios[campo] is None:
            raise BusinessRule(f"El campo '{campo}' no puede ser nulo")
    if cambios.get("codigo") and repo.proceso_codigo_existe(db, tenant_id, cambios["codigo"], proceso_id):
        raise Conflict(f"Ya existe un proceso con el código '{cambios['codigo']}'")
    for k, v in cambios.items():
        setattr(p, k, v)
    _commit(db)
    return p


def eliminar_proceso(db: Session, tenant_id: uuid.UUID, proceso_id: int) -> None:
    p = obtener_proceso(db, tenant_id, proceso_id)
    n = db.scalar(
        select(func.count()).where(PuestoProceso.tenant_id == tenant_id, PuestoProceso.proceso_id == proceso_id)
    )
    if n:
        raise Conflict(f"No se puede eliminar: el proceso está vinculado a {n} puesto(s)")
    db.delete(p)
    _commit(db)


# ================================================================== ORGANIGRAMA (lectura)
def organigrama(db: Session, tenant_id: uuid.UUID) -> list[dict]:
    areas = db.scalars(select(Area).where(Area.tenant_id == tenant_id).order_by(Area.nombre)).all()
    puestos = db.scalars(select(Puesto).where(Puesto.tenant_id == tenant_id).order_by(Puesto.nombre)).all()
    if "org_area_scope" in db.info:
        scope = db.info["org_area_scope"]
        areas = [a for a in areas if a.id in scope]
        puestos = [p for p in puestos if p.area_id in scope]
    nodos = {
        a.id: {
            "id": a.id,
            "nombre": a.nombre,
            "tipo": a.tipo,
            "area_padre_id": a.area_padre_id,
            "puestos": [],
            "subareas": [],
        }
        for a in areas
    }
    for p in puestos:
        nodos[p.area_id]["puestos"].append(
            {
                "id": p.id,
                "codigo": p.codigo,
                "nombre": p.nombre,
                "estado": p.estado,
                "reporta_a_puesto_id": p.reporta_a_puesto_id,
            }
        )
    raices = []
    for a in areas:
        if a.area_padre_id is None:
            raices.append(nodos[a.id])
        else:
            nodos[a.area_padre_id]["subareas"].append(nodos[a.id])
    return raices
