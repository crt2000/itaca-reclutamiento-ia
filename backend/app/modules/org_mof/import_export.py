"""Importación masiva y exportación del organigrama (Excel/CSV; perfil de puesto en Word en import_word.py).

Flujo de importación:
1. `vista_previa`: se lee el archivo, se valida fila por fila contra la base y
   contra el propio archivo, y se guarda un lote en estado `vista_previa`.
   NO se modifica ningún área ni puesto.
2. `confirmar`: se vuelve a validar (la base pudo cambiar) y, si no hay ningún
   error, se aplica todo en UNA transacción. Si algo falla no se guarda nada.

Una fila = un puesto. Una fila con `area` pero sin `codigo_puesto` ni `puesto`
solo declara un área (sirve para áreas sin puestos).
"""
import csv
import io
import unicodedata
import uuid
from dataclasses import dataclass, field

from openpyxl import Workbook, load_workbook
from openpyxl.styles import Alignment, Font, PatternFill
from openpyxl.worksheet.datavalidation import DataValidation
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.core.config import settings
from app.core.db import utcnow
from app.core.errors import BusinessRule, Conflict, NotFound
from app.modules.org_mof.models import (
    ESTADOS_PUESTO,
    ROLES_PROCESO,
    TIPOS_AREA,
    Area,
    LoteImportacion,
    ProcesoMapro,
    Puesto,
    PuestoMOF,
    PuestoProceso,
)
from app.modules.org_mof import import_word
from app.modules.org_mof.service import crea_ciclo

# (columna, obligatoria, descripción para la hoja de instrucciones)
COLUMNAS: list[tuple[str, bool, str]] = [
    ("codigo_puesto", True, "Código único del puesto en la empresa (ej. MKT-001). Si ya existe, el puesto se ACTUALIZA."),
    ("puesto", True, "Nombre del puesto."),
    ("area", True, "Nombre del área donde está el puesto. Si no existe, se crea."),
    ("area_padre", False, "Área superior de 'area'. Vacío = área raíz (unidad de negocio). Debe existir o estar en otra fila."),
    ("tipo_area", False, "Tipo del área si se crea: " + ", ".join(TIPOS_AREA) + ". Por defecto: area."),
    ("reporta_a", False, "codigo_puesto del jefe directo (en la base o en este archivo). Vacío = no reporta a nadie."),
    ("estado", False, "activo o inactivo. Por defecto: activo."),
    ("mision", False, "Misión u objetivo del puesto."),
    ("funciones_principales", False, "Lista separada por ';'. Obligatoria si se llena cualquier otro campo MOF."),
    ("responsabilidades", False, "Lista separada por ';'."),
    ("competencias_blandas", False, "Lista separada por ';'."),
    ("requisitos_minimos", False, "Lista separada por ';'."),
    ("requisitos_deseables", False, "Lista separada por ';'."),
    ("procesos_mapro", False, "Códigos de procesos MAPRO separados por ';'. Opcional ':responsable' o ':participa' (ej. MAP-01:responsable)."),
]
NOMBRES_COLUMNAS = [c[0] for c in COLUMNAS]
OBLIGATORIAS = [c[0] for c in COLUMNAS if c[1]]
CAMPOS_LISTA_MOF = [
    "funciones_principales",
    "responsabilidades",
    "competencias_blandas",
    "requisitos_minimos",
    "requisitos_deseables",
]
CAMPOS_MOF = ["mision", *CAMPOS_LISTA_MOF]


# ================================================================== Lectura de archivos
def _normalizar_cabecera(valor) -> str:
    texto = unicodedata.normalize("NFKD", str(valor or "")).encode("ascii", "ignore").decode()
    return "_".join(texto.strip().lower().replace("-", " ").split())


def _celda(valor) -> str:
    if valor is None:
        return ""
    if isinstance(valor, float) and valor.is_integer():
        return str(int(valor))
    return str(valor).strip()


def _filas_desde_tabla(tabla: list[list]) -> list[dict]:
    if not tabla:
        raise BusinessRule("El archivo está vacío")
    cabecera = [_normalizar_cabecera(c) for c in tabla[0]]
    faltan = [c for c in OBLIGATORIAS if c not in cabecera]
    if faltan:
        raise BusinessRule(
            "Faltan columnas obligatorias en la cabecera",
            [{"fila": 1, "columna": c, "motivo": "columna obligatoria no encontrada"} for c in faltan],
        )
    filas = []
    for i, valores in enumerate(tabla[1:], start=2):
        datos = {col: "" for col in NOMBRES_COLUMNAS}
        for col, valor in zip(cabecera, valores):
            if col in datos:
                datos[col] = _celda(valor)
        if any(datos.values()):
            filas.append({"fila": i, "datos": datos})
    if not filas:
        raise BusinessRule("El archivo no tiene filas de datos")
    if len(filas) > settings.import_max_rows:
        raise BusinessRule(f"El archivo supera el máximo de {settings.import_max_rows} filas")
    return filas


def leer_archivo(nombre: str, contenido: bytes) -> tuple[str, list[dict]]:
    if len(contenido) > settings.import_max_bytes:
        raise BusinessRule(f"El archivo supera {settings.import_max_bytes // (1024 * 1024)} MB")
    extension = nombre.lower().rsplit(".", 1)[-1] if "." in nombre else ""

    if extension == "xlsx":
        if not contenido.startswith(b"PK"):
            raise BusinessRule("El archivo no es un Excel .xlsx válido")
        try:
            libro = load_workbook(io.BytesIO(contenido), read_only=True, data_only=True)
        except Exception as exc:  # archivo corrupto o con formato no soportado
            raise BusinessRule("No se pudo leer el Excel") from exc
        hoja = libro["Organigrama"] if "Organigrama" in libro.sheetnames else libro.worksheets[0]
        tabla = [list(r) for r in hoja.iter_rows(values_only=True)]
        libro.close()
        return "xlsx", _filas_desde_tabla(tabla)

    if extension == "csv":
        for codificacion in ("utf-8-sig", "cp1252"):
            try:
                texto = contenido.decode(codificacion)
                break
            except UnicodeDecodeError:
                continue
        primera = texto.splitlines()[0] if texto else ""
        separador = ";" if primera.count(";") > primera.count(",") else ","
        tabla = list(csv.reader(io.StringIO(texto), delimiter=separador))
        return "csv", _filas_desde_tabla(tabla)

    if extension == "doc":
        raise BusinessRule("Formato .doc no soportado: guarde el documento como .docx")
    raise BusinessRule("Formato no soportado: use .xlsx, .csv o .docx (un perfil de puesto por documento)")


# ================================================================== Validación
def _lista(valor: str) -> list[str]:
    partes = [p.strip() for p in valor.replace("\r", "\n").replace("\n", ";").split(";")]
    vistos, out = set(), []
    for p in partes:
        if p and p not in vistos:
            vistos.add(p)
            out.append(p)
    return out


@dataclass
class AreaNueva:
    nombre: str
    padre: str | None  # nombre (en minúsculas) del área padre
    tipo: str
    fila: int


@dataclass
class Analisis:
    filas: list[dict] = field(default_factory=list)
    errores: list[dict] = field(default_factory=list)
    areas_nuevas: dict[str, AreaNueva] = field(default_factory=dict)  # clave: nombre en minúsculas
    puestos: list[dict] = field(default_factory=list)  # filas de puesto ya normalizadas y válidas

    def error(self, fila: int, columna: str, motivo: str) -> None:
        self.errores.append({"fila": fila, "columna": columna, "motivo": motivo})

    @property
    def resumen(self) -> dict:
        filas_con_error = {e["fila"] for e in self.errores}
        return {
            "total_filas": len(self.filas),
            "filas_validas": sum(1 for f in self.filas if f["fila"] not in filas_con_error),
            "filas_con_errores": len(filas_con_error),
            "total_errores": len(self.errores),
            "areas_a_crear": sorted(a.nombre for a in self.areas_nuevas.values()),
            "puestos_a_crear": sum(1 for f in self.filas if f["accion"] == "crear"),
            "puestos_a_actualizar": sum(1 for f in self.filas if f["accion"] == "actualizar"),
        }


def analizar(db: Session, tenant_id: uuid.UUID, filas: list[dict]) -> Analisis:
    a = Analisis()

    areas_db = db.scalars(select(Area).where(Area.tenant_id == tenant_id)).all()
    areas_por_id = {ar.id: ar for ar in areas_db}
    areas_por_nombre: dict[str, list[Area]] = {}
    for ar in areas_db:
        areas_por_nombre.setdefault(ar.nombre.lower(), []).append(ar)

    puestos_db = {p.codigo.lower(): p for p in db.scalars(select(Puesto).where(Puesto.tenant_id == tenant_id))}
    procesos_db = {
        p.codigo.lower(): p for p in db.scalars(select(ProcesoMapro).where(ProcesoMapro.tenant_id == tenant_id))
    }
    codigos_en_archivo: dict[str, int] = {}

    def nombre_padre_db(area: Area) -> str | None:
        padre = areas_por_id.get(area.area_padre_id) if area.area_padre_id else None
        return padre.nombre.lower() if padre else None

    # ---- Paso 1: validación de cada fila por separado
    for f in filas:
        n, d = f["fila"], f["datos"]
        errores_antes = len(a.errores)
        es_fila_area = not d["codigo_puesto"] and not d["puesto"]

        if not d["area"]:
            a.error(n, "area", "Campo obligatorio")
        elif len(d["area"]) > 150:
            a.error(n, "area", "Máximo 150 caracteres")
        if d["area_padre"] and d["area_padre"].lower() == d["area"].lower():
            a.error(n, "area_padre", "Un área no puede ser su propia área padre")
        tipo = (d["tipo_area"] or "area").lower()
        if tipo not in TIPOS_AREA:
            a.error(n, "tipo_area", f"Valor inválido. Use: {', '.join(TIPOS_AREA)}")

        accion = None
        if not es_fila_area:
            codigo = d["codigo_puesto"]
            if not codigo:
                a.error(n, "codigo_puesto", "Campo obligatorio")
            elif len(codigo) > 30:
                a.error(n, "codigo_puesto", "Máximo 30 caracteres")
            elif codigo.lower() in codigos_en_archivo:
                a.error(n, "codigo_puesto", f"Código repetido (ya usado en la fila {codigos_en_archivo[codigo.lower()]})")
            else:
                codigos_en_archivo[codigo.lower()] = n
                accion = "actualizar" if codigo.lower() in puestos_db else "crear"
            if not d["puesto"]:
                a.error(n, "puesto", "Campo obligatorio")
            elif len(d["puesto"]) > 150:
                a.error(n, "puesto", "Máximo 150 caracteres")
            if d["reporta_a"] and codigo and d["reporta_a"].lower() == codigo.lower():
                a.error(n, "reporta_a", "Un puesto no puede reportarse a sí mismo")
            estado = (d["estado"] or "activo").lower()
            if estado not in ESTADOS_PUESTO:
                a.error(n, "estado", "Valor inválido. Use: activo o inactivo")

            listas = {c: _lista(d[c]) for c in CAMPOS_LISTA_MOF}
            for c, items in listas.items():
                if len(items) > 50:
                    a.error(n, c, "Máximo 50 elementos")
                if any(len(i) > 500 for i in items):
                    a.error(n, c, "Cada elemento admite máximo 500 caracteres")
            tiene_mof = bool(d["mision"]) or any(listas.values())
            if tiene_mof and not listas["funciones_principales"]:
                a.error(n, "funciones_principales", "Obligatorio cuando se llenan datos del MOF")

            procesos = []
            for item in _lista(d["procesos_mapro"]):
                cod, _, rol = item.partition(":")
                cod, rol = cod.strip(), (rol.strip().lower() or "participa")
                if cod.lower() not in procesos_db:
                    a.error(n, "procesos_mapro", f"El proceso '{cod}' no existe")
                elif rol not in ROLES_PROCESO:
                    a.error(n, "procesos_mapro", f"Rol '{rol}' inválido para '{cod}'. Use responsable o participa")
                elif any(p["codigo"].lower() == cod.lower() for p in procesos):
                    a.error(n, "procesos_mapro", f"Proceso '{cod}' repetido")
                else:
                    procesos.append({"codigo": procesos_db[cod.lower()].codigo, "rol": rol})

        a.filas.append({"fila": n, "accion": accion, "valido": True, "datos": d})
        if len(a.errores) == errores_antes and not es_fila_area:
            a.puestos.append(
                {
                    "fila": n,
                    "codigo": d["codigo_puesto"],
                    "nombre": d["puesto"],
                    "area": d["area"].lower(),
                    "reporta_a": d["reporta_a"] or None,
                    "estado": estado,
                    "mof": (
                        {"mision": d["mision"] or None, **listas} if tiene_mof else None
                    ),
                    "procesos": procesos if d["procesos_mapro"] else None,
                }
            )

    # ---- Paso 2: áreas (existentes o nuevas) y sus padres
    for f in filas:
        n, d = f["fila"], f["datos"]
        if not d["area"]:
            continue
        clave, padre = d["area"].lower(), (d["area_padre"].lower() or None)
        existentes = areas_por_nombre.get(clave, [])
        if len(existentes) > 1:
            a.error(n, "area", f"Hay {len(existentes)} áreas llamadas '{d['area']}'. Renómbrelas para importar")
        elif len(existentes) == 1:
            if d["area_padre"] and nombre_padre_db(existentes[0]) != padre:
                a.error(n, "area_padre", f"El área '{d['area']}' ya existe con otra área padre")
        else:
            nueva = a.areas_nuevas.get(clave)
            if nueva is None:
                a.areas_nuevas[clave] = AreaNueva(d["area"], padre, (d["tipo_area"] or "area").lower(), n)
            elif d["area_padre"] and nueva.padre != padre:
                a.error(n, "area_padre", f"El área '{d['area']}' tiene otra área padre en la fila {nueva.fila}")

    for clave, nueva in a.areas_nuevas.items():
        if nueva.padre is None:
            continue
        en_db = areas_por_nombre.get(nueva.padre, [])
        if len(en_db) > 1:
            a.error(nueva.fila, "area_padre", f"El área padre '{nueva.padre}' es ambigua (hay {len(en_db)} con ese nombre)")
        elif not en_db and nueva.padre not in a.areas_nuevas:
            a.error(nueva.fila, "area_padre", "El área padre no existe ni aparece como 'area' en el archivo")
    # ciclos entre áreas nuevas (A dentro de B y B dentro de A)
    padres_nuevas = {k: v.padre if v.padre in a.areas_nuevas else None for k, v in a.areas_nuevas.items()}
    for clave, nueva in a.areas_nuevas.items():
        if padres_nuevas[clave] and crea_ciclo(padres_nuevas, clave, padres_nuevas[clave]):
            a.error(nueva.fila, "area_padre", "Las áreas del archivo forman un ciclo")

    # ---- Paso 3: línea de mando (reporta_a) con el estado final: base + archivo
    jefes_final = {cod: (p.reporta_a_puesto_id, p) for cod, p in puestos_db.items()}
    id_a_codigo = {p.id: cod for cod, p in puestos_db.items()}
    mapa = {cod: id_a_codigo.get(jefe_id) for cod, (jefe_id, _) in jefes_final.items()}
    for p in a.puestos:
        mapa[p["codigo"].lower()] = p["reporta_a"].lower() if p["reporta_a"] else None
    for f in filas:  # códigos con error también existen en el archivo como destino de reporta_a
        if f["datos"]["codigo_puesto"]:
            mapa.setdefault(f["datos"]["codigo_puesto"].lower(), None)
    for p in a.puestos:
        jefe = p["reporta_a"]
        if not jefe:
            continue
        if jefe.lower() not in mapa:
            a.error(p["fila"], "reporta_a", f"El puesto '{jefe}' no existe ni está en el archivo")
        elif crea_ciclo(mapa, p["codigo"].lower(), jefe.lower()):
            a.error(p["fila"], "reporta_a", "La línea de mando forma un ciclo")

    # ---- marcar filas inválidas
    con_error = {e["fila"] for e in a.errores}
    for f in a.filas:
        f["valido"] = f["fila"] not in con_error
    a.puestos = [p for p in a.puestos if p["fila"] not in con_error]
    a.errores.sort(key=lambda e: (e["fila"], e["columna"]))
    return a


# ================================================================== Aplicar
def _aplicar(db: Session, tenant_id: uuid.UUID, a: Analisis) -> None:
    areas = {ar.nombre.lower(): ar for ar in db.scalars(select(Area).where(Area.tenant_id == tenant_id))}

    pendientes = dict(a.areas_nuevas)
    while pendientes:  # crea primero los padres
        avance = False
        for clave, nueva in list(pendientes.items()):
            if nueva.padre is None or nueva.padre in areas:
                padre = areas[nueva.padre] if nueva.padre else None
                area = Area(
                    tenant_id=tenant_id,
                    nombre=nueva.nombre,
                    tipo=nueva.tipo,
                    area_padre_id=padre.id if padre else None,
                )
                db.add(area)
                db.flush()
                areas[clave] = area
                del pendientes[clave]
                avance = True
        if not avance:
            raise BusinessRule("No se pudo resolver la jerarquía de áreas")

    puestos = {p.codigo.lower(): p for p in db.scalars(select(Puesto).where(Puesto.tenant_id == tenant_id))}
    procesos = {
        p.codigo.lower(): p for p in db.scalars(select(ProcesoMapro).where(ProcesoMapro.tenant_id == tenant_id))
    }

    # 1) crear/actualizar puestos sin jefe (el jefe puede estar más abajo en el archivo)
    for fila in a.puestos:
        puesto = puestos.get(fila["codigo"].lower())
        if puesto is None:
            puesto = Puesto(tenant_id=tenant_id, codigo=fila["codigo"])
            db.add(puesto)
            puestos[fila["codigo"].lower()] = puesto
        puesto.nombre = fila["nombre"]
        puesto.area_id = areas[fila["area"]].id
        puesto.estado = fila["estado"]
    db.flush()

    # 2) línea de mando, MOF y procesos
    for fila in a.puestos:
        puesto = puestos[fila["codigo"].lower()]
        puesto.reporta_a_puesto_id = puestos[fila["reporta_a"].lower()].id if fila["reporta_a"] else None
        if fila["mof"] is not None:
            mof = db.scalar(
                select(PuestoMOF).where(PuestoMOF.tenant_id == tenant_id, PuestoMOF.puesto_id == puesto.id)
            )
            if mof is None:
                db.add(PuestoMOF(tenant_id=tenant_id, puesto_id=puesto.id, version=1, **fila["mof"]))
            else:
                for k, v in fila["mof"].items():
                    setattr(mof, k, v)
                mof.version += 1
        if fila["procesos"] is not None:
            for v in db.scalars(
                select(PuestoProceso).where(PuestoProceso.tenant_id == tenant_id, PuestoProceso.puesto_id == puesto.id)
            ):
                db.delete(v)
            db.flush()
            for pr in fila["procesos"]:
                db.add(
                    PuestoProceso(
                        tenant_id=tenant_id,
                        puesto_id=puesto.id,
                        proceso_id=procesos[pr["codigo"].lower()].id,
                        rol=pr["rol"],
                    )
                )
    db.flush()


# ================================================================== Lotes
def _lote_a_dict(lote: LoteImportacion) -> dict:
    return {
        "id": str(lote.id),
        "archivo_nombre": lote.archivo_nombre,
        "formato": lote.formato,
        "estado": lote.estado,
        "resumen": lote.resumen,
        "errores": lote.errores,
        "filas": [{k: f[k] for k in ("fila", "accion", "valido", "datos")} for f in lote.filas],
        "created_at": lote.created_at,
        "confirmado_at": lote.confirmado_at,
    }


def crear_vista_previa(
    db: Session, tenant_id: uuid.UUID, nombre: str, contenido: bytes, usuario: str | None = None
) -> dict:
    documento = None
    if nombre.lower().endswith(".docx"):
        # S6-A6: el Word se convierte en una fila de la plantilla y sigue el mismo flujo que Excel/CSV.
        filas, documento = import_word.leer_docx(nombre, contenido)
        import_word.completar(db, tenant_id, filas, documento)
        formato = "docx"
    else:
        formato, filas = leer_archivo(nombre, contenido)
    a = analizar(db, tenant_id, filas)
    lote = LoteImportacion(
        tenant_id=tenant_id,
        archivo_nombre=nombre[:255],
        formato=formato,
        estado="vista_previa",
        filas=a.filas,
        errores=a.errores,
        resumen={**a.resumen, "documento": documento} if documento else a.resumen,
        creado_por=usuario,
    )
    db.add(lote)
    db.commit()
    return _lote_a_dict(lote)


def _get_lote(db: Session, tenant_id: uuid.UUID, lote_id: uuid.UUID) -> LoteImportacion:
    lote = db.scalar(
        select(LoteImportacion).where(LoteImportacion.tenant_id == tenant_id, LoteImportacion.id == lote_id)
    )
    if not lote:
        raise NotFound("Lote de importación no encontrado")
    return lote


def obtener_lote(db: Session, tenant_id: uuid.UUID, lote_id: uuid.UUID) -> dict:
    return _lote_a_dict(_get_lote(db, tenant_id, lote_id))


def confirmar_lote(db: Session, tenant_id: uuid.UUID, lote_id: uuid.UUID) -> dict:
    lote = _get_lote(db, tenant_id, lote_id)
    if lote.estado != "vista_previa":
        raise Conflict(f"El lote ya está en estado '{lote.estado}'")

    filas = [{"fila": f["fila"], "datos": f["datos"]} for f in lote.filas]
    a = analizar(db, tenant_id, filas)  # se revalida: la base pudo cambiar desde la vista previa
    if a.errores:
        lote.errores, lote.resumen, lote.filas = a.errores, a.resumen, a.filas
        db.commit()
        raise BusinessRule(
            f"La carga tiene {len(a.errores)} error(es). No se guardó nada: corrija el archivo y vuelva a subirlo",
            a.errores,
        )
    try:
        _aplicar(db, tenant_id, a)
        lote.estado = "confirmado"
        lote.confirmado_at = utcnow()
        lote.resumen = a.resumen
        from app.modules.auth_tenant.audit import before_commit
        before_commit(db, import_name=lote.archivo_nombre)
        db.commit()  # todo o nada
    except Exception:
        db.rollback()
        raise
    return _lote_a_dict(lote)


# ================================================================== Exportación / plantilla
def filas_exportacion(db: Session, tenant_id: uuid.UUID) -> list[list[str]]:
    areas = {a.id: a for a in db.scalars(select(Area).where(Area.tenant_id == tenant_id))}
    puestos = db.scalars(select(Puesto).where(Puesto.tenant_id == tenant_id)).all()
    por_id = {p.id: p for p in puestos}
    mofs = {m.puesto_id: m for m in db.scalars(select(PuestoMOF).where(PuestoMOF.tenant_id == tenant_id))}
    vinculos: dict[int, list[str]] = {}
    for v, codigo in db.execute(
        select(PuestoProceso, ProcesoMapro.codigo)
        .join(ProcesoMapro, (ProcesoMapro.id == PuestoProceso.proceso_id) & (ProcesoMapro.tenant_id == PuestoProceso.tenant_id))
        .where(PuestoProceso.tenant_id == tenant_id)
        .order_by(ProcesoMapro.codigo)
    ):
        vinculos.setdefault(v.puesto_id, []).append(f"{codigo}:{v.rol}")

    def ruta(area: Area) -> list[str]:
        partes, actual, pasos = [], area, 0
        while actual is not None and pasos < 1000:
            partes.append(actual.nombre.lower())
            actual = areas.get(actual.area_padre_id) if actual.area_padre_id else None
            pasos += 1
        return list(reversed(partes))

    filas: list[tuple[list[str], list[str]]] = []
    con_puestos = {p.area_id for p in puestos}
    for area in areas.values():  # áreas sin puestos: fila solo de área
        if area.id not in con_puestos:
            padre = areas.get(area.area_padre_id)
            fila = {c: "" for c in NOMBRES_COLUMNAS}
            fila.update(area=area.nombre, area_padre=padre.nombre if padre else "", tipo_area=area.tipo)
            filas.append((ruta(area) + [""], [fila[c] for c in NOMBRES_COLUMNAS]))
    for p in puestos:
        area = areas[p.area_id]
        padre = areas.get(area.area_padre_id)
        mof = mofs.get(p.id)
        fila = {
            "codigo_puesto": p.codigo,
            "puesto": p.nombre,
            "area": area.nombre,
            "area_padre": padre.nombre if padre else "",
            "tipo_area": area.tipo,
            "reporta_a": por_id[p.reporta_a_puesto_id].codigo if p.reporta_a_puesto_id else "",
            "estado": p.estado,
            "mision": (mof.mision or "") if mof else "",
            "procesos_mapro": "; ".join(vinculos.get(p.id, [])),
        }
        for c in CAMPOS_LISTA_MOF:
            fila[c] = "; ".join(getattr(mof, c) or []) if mof else ""
        filas.append((ruta(area) + [p.codigo.lower()], [fila[c] for c in NOMBRES_COLUMNAS]))
    filas.sort(key=lambda x: x[0])
    return [f for _, f in filas]


def _hoja_datos(libro: Workbook, filas: list[list[str]]) -> None:
    hoja = libro.active
    hoja.title = "Organigrama"
    hoja.append(NOMBRES_COLUMNAS)
    for fila in filas:
        hoja.append(fila)
    relleno = PatternFill("solid", fgColor="1F3A5F")
    for i, (_, obligatoria, _) in enumerate(COLUMNAS, start=1):
        celda = hoja.cell(row=1, column=i)
        celda.font = Font(bold=True, color="FFFFFF")
        celda.fill = relleno if obligatoria else PatternFill("solid", fgColor="3E6A9E")
        celda.alignment = Alignment(vertical="center")
        ancho = 40 if celda.value in CAMPOS_MOF or celda.value == "procesos_mapro" else 20
        hoja.column_dimensions[celda.column_letter].width = ancho
    hoja.freeze_panes = "A2"

    col = {c: hoja.cell(row=1, column=i).column_letter for i, c in enumerate(NOMBRES_COLUMNAS, start=1)}
    dv_tipo = DataValidation(type="list", formula1='"' + ",".join(TIPOS_AREA) + '"', allow_blank=True)
    dv_estado = DataValidation(type="list", formula1='"activo,inactivo"', allow_blank=True)
    hoja.add_data_validation(dv_tipo)
    hoja.add_data_validation(dv_estado)
    dv_tipo.add(f"{col['tipo_area']}2:{col['tipo_area']}5000")
    dv_estado.add(f"{col['estado']}2:{col['estado']}5000")


def _hoja_instrucciones(libro: Workbook) -> None:
    hoja = libro.create_sheet("Instrucciones")
    hoja.append(["columna", "obligatoria", "descripción"])
    for c in hoja[1]:
        c.font = Font(bold=True)
    for nombre, obligatoria, desc in COLUMNAS:
        hoja.append([nombre, "sí" if obligatoria else "no", desc])
    hoja.append([])
    for linea in (
        "Una fila = un puesto. Una fila con 'area' pero sin 'codigo_puesto' ni 'puesto' solo crea el área.",
        "Si el codigo_puesto ya existe, el puesto se actualiza. Si los campos MOF o procesos_mapro van vacíos, se conservan los actuales.",
        "Primero se hace una vista previa con los errores por fila. La carga solo se aplica si no hay ningún error (todo o nada).",
        "Los nombres de área deben ser únicos dentro de la empresa para poder importarlos.",
    ):
        hoja.append([linea])
    hoja.column_dimensions["A"].width = 24
    hoja.column_dimensions["B"].width = 12
    hoja.column_dimensions["C"].width = 110


def a_xlsx(filas: list[list[str]], instrucciones: bool = False) -> bytes:
    libro = Workbook()
    _hoja_datos(libro, filas)
    if instrucciones:
        _hoja_instrucciones(libro)
    salida = io.BytesIO()
    libro.save(salida)
    return salida.getvalue()


def a_csv(filas: list[list[str]]) -> bytes:
    salida = io.StringIO()
    escritor = csv.writer(salida, lineterminator="\n")
    escritor.writerow(NOMBRES_COLUMNAS)
    escritor.writerows(filas)
    return salida.getvalue().encode("utf-8-sig")  # BOM para que Excel muestre bien las tildes


FILAS_EJEMPLO = [
    ["", "", "Marketing", "", "unidad_negocio", "", "", "", "", "", "", "", "", ""],
    [
        "MKT-001", "Gerente de Marketing", "Marketing", "", "unidad_negocio", "", "activo",
        "Dirigir la estrategia de marketing de la unidad",
        "Definir el plan de marketing anual; Aprobar campañas",
        "Cumplimiento del presupuesto", "Liderazgo; Comunicación",
        "Bachiller en Marketing; 5 años de experiencia", "Maestría en Marketing Digital", "",
    ],
    [
        "MKT-002", "Diseñador Gráfico", "Diseño", "Marketing", "area", "MKT-001", "activo",
        "Producir las piezas gráficas de las convocatorias",
        "Diseñar flyers; Gestionar versiones de piezas", "Respetar la identidad visual",
        "Creatividad; Trabajo en equipo", "Dominio de Adobe Illustrator", "Motion graphics", "",
    ],
]


def plantilla_xlsx() -> bytes:
    return a_xlsx(FILAS_EJEMPLO, instrucciones=True)


def plantilla_csv() -> bytes:
    return a_csv(FILAS_EJEMPLO)
