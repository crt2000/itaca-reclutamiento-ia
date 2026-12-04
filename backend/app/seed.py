"""Datos de prueba del módulo org_mof: 2 unidades de negocio (Marketing y Conversemos).

Uso:
    python -m app.seed                       # tenant de prueba (DEV_TENANT_ID)
    python -m app.seed --tenant <uuid>       # otra empresa (para probar aislamiento)
    python -m app.seed --reset               # borra los datos org de ese tenant y vuelve a sembrar

Los MOF son DATOS DE EJEMPLO hasta recibir los MOF reales de Ítaca.
"""
import argparse
import uuid

from sqlalchemy import delete, select

from app.core.config import settings
from app.core.db import SessionLocal
from app.modules.org_mof import service
from app.modules.org_mof.models import Area, LoteImportacion, ProcesoMapro, Puesto, PuestoMOF, PuestoProceso
from app.modules.org_mof.schemas import AreaCreate, MOFIn, ProcesoCreate, ProcesoVinculo, PuestoCreate

PROCESOS = [
    ("MAP-MKT-01", "Diseño de piezas gráficas", "Solicitud, diseño, revisión y aprobación de piezas."),
    ("MAP-MKT-02", "Gestión de redes sociales", "Planificación y publicación de contenidos en redes."),
    ("MAP-MKT-03", "Planificación de campañas", "Definición de objetivos, público y presupuesto de campañas."),
    ("MAP-CON-01", "Atención de consultas", "Recepción y respuesta de consultas de usuarios."),
    ("MAP-CON-02", "Seguimiento de casos", "Registro y cierre de casos derivados."),
    ("MAP-CON-03", "Control de calidad de la atención", "Monitoreo y retroalimentación de las atenciones."),
]

# (nombre, tipo, padre)
AREAS = [
    ("Marketing", "unidad_negocio", None),
    ("Diseño y Contenido", "area", "Marketing"),
    ("Marketing Digital", "area", "Marketing"),
    ("Conversemos", "unidad_negocio", None),
    ("Atención al Cliente", "area", "Conversemos"),
    ("Calidad", "area", "Conversemos"),
]

# (codigo, nombre, area, reporta_a, mof, procesos)
PUESTOS = [
    (
        "MKT-001", "Gerente de Marketing", "Marketing", None,
        {
            "mision": "Dirigir la estrategia de marketing y comunicación de la unidad.",
            "funciones_principales": ["Definir el plan anual de marketing", "Aprobar campañas y piezas clave", "Gestionar el presupuesto del área"],
            "responsabilidades": ["Cumplimiento de metas de la unidad", "Uso eficiente del presupuesto"],
            "competencias_blandas": ["Liderazgo", "Pensamiento estratégico", "Comunicación efectiva"],
            "requisitos_minimos": ["Titulado en Marketing, Comunicación o afines", "5 años de experiencia en cargos similares"],
            "requisitos_deseables": ["Maestría en Marketing Digital", "Inglés intermedio"],
        },
        [("MAP-MKT-03", "responsable")],
    ),
    (
        "MKT-002", "Coordinador de Diseño y Contenido", "Diseño y Contenido", "MKT-001",
        {
            "mision": "Asegurar la calidad y oportunidad de las piezas y contenidos.",
            "funciones_principales": ["Asignar y priorizar solicitudes de diseño", "Revisar piezas antes de su aprobación"],
            "responsabilidades": ["Cumplimiento de la identidad visual", "Plazos de entrega del equipo"],
            "competencias_blandas": ["Organización", "Trabajo en equipo", "Atención al detalle"],
            "requisitos_minimos": ["Bachiller en Diseño Gráfico o Comunicación", "3 años de experiencia"],
            "requisitos_deseables": ["Experiencia coordinando equipos creativos"],
        },
        [("MAP-MKT-01", "responsable")],
    ),
    (
        "MKT-003", "Diseñador Gráfico", "Diseño y Contenido", "MKT-002",
        {
            "mision": "Producir piezas gráficas alineadas a la identidad visual.",
            "funciones_principales": ["Diseñar flyers y piezas de convocatoria", "Gestionar versiones y correcciones"],
            "responsabilidades": ["Entregar piezas en los plazos acordados"],
            "competencias_blandas": ["Creatividad", "Apertura a la retroalimentación"],
            "requisitos_minimos": ["Técnico o bachiller en Diseño Gráfico", "Dominio de Illustrator y Photoshop"],
            "requisitos_deseables": ["Motion graphics", "Figma"],
        },
        [("MAP-MKT-01", "participa")],
    ),
    (
        "MKT-004", "Redactor de Contenidos", "Diseño y Contenido", "MKT-002",
        {
            "mision": "Redactar textos claros y persuasivos para los canales de la unidad.",
            "funciones_principales": ["Redactar textos de convocatorias y publicaciones", "Corregir estilo y ortografía"],
            "responsabilidades": ["Coherencia del tono de comunicación"],
            "competencias_blandas": ["Comunicación escrita", "Creatividad"],
            "requisitos_minimos": ["Bachiller en Comunicación o Periodismo"],
            "requisitos_deseables": ["Conocimientos de SEO"],
        },
        [("MAP-MKT-02", "participa")],
    ),
    (
        "MKT-005", "Especialista en Marketing Digital", "Marketing Digital", "MKT-001",
        {
            "mision": "Gestionar la presencia digital y las campañas pagadas.",
            "funciones_principales": ["Configurar y optimizar campañas digitales", "Elaborar reportes de resultados"],
            "responsabilidades": ["Rendimiento de las campañas digitales"],
            "competencias_blandas": ["Orientación a resultados", "Pensamiento analítico"],
            "requisitos_minimos": ["Bachiller en Marketing o afines", "2 años en marketing digital"],
            "requisitos_deseables": ["Certificación en Google Ads o Meta Ads"],
        },
        [("MAP-MKT-02", "responsable"), ("MAP-MKT-03", "participa")],
    ),
    (
        "MKT-006", "Community Manager", "Marketing Digital", "MKT-005",
        {
            "mision": "Gestionar la comunidad y la interacción en redes sociales.",
            "funciones_principales": ["Publicar contenidos según el calendario", "Responder comentarios y mensajes"],
            "responsabilidades": ["Reputación de la marca en redes"],
            "competencias_blandas": ["Empatía", "Comunicación efectiva"],
            "requisitos_minimos": ["Estudios en Comunicación o Marketing", "1 año de experiencia"],
            "requisitos_deseables": ["Manejo de herramientas de programación de publicaciones"],
        },
        [("MAP-MKT-02", "participa")],
    ),
    (
        "CON-001", "Gerente de Conversemos", "Conversemos", None,
        {
            "mision": "Dirigir la operación de atención de la unidad Conversemos.",
            "funciones_principales": ["Definir indicadores de servicio", "Supervisar la operación de atención y calidad"],
            "responsabilidades": ["Nivel de servicio de la unidad"],
            "competencias_blandas": ["Liderazgo", "Toma de decisiones"],
            "requisitos_minimos": ["Titulado en Administración, Psicología o afines", "5 años de experiencia"],
            "requisitos_deseables": ["Experiencia en centros de contacto"],
        },
        [],
    ),
    (
        "CON-002", "Supervisor de Atención", "Atención al Cliente", "CON-001",
        {
            "mision": "Coordinar al equipo de asesores y asegurar la atención oportuna.",
            "funciones_principales": ["Programar turnos de asesores", "Atender casos escalados"],
            "responsabilidades": ["Tiempos de respuesta del equipo"],
            "competencias_blandas": ["Liderazgo", "Manejo de conflictos"],
            "requisitos_minimos": ["Bachiller en carreras afines", "2 años supervisando equipos"],
            "requisitos_deseables": ["Conocimiento de herramientas CRM"],
        },
        [("MAP-CON-01", "responsable"), ("MAP-CON-02", "responsable")],
    ),
    (
        "CON-003", "Asesor de Atención", "Atención al Cliente", "CON-002",
        {
            "mision": "Brindar orientación clara y empática a los usuarios.",
            "funciones_principales": ["Responder consultas por los canales asignados", "Registrar los casos atendidos"],
            "responsabilidades": ["Calidad de la información brindada"],
            "competencias_blandas": ["Empatía", "Escucha activa", "Tolerancia a la presión"],
            "requisitos_minimos": ["Secundaria completa", "6 meses en atención al cliente"],
            "requisitos_deseables": ["Estudios técnicos o universitarios"],
        },
        [("MAP-CON-01", "participa")],
    ),
    (
        "CON-004", "Analista de Calidad", "Calidad", "CON-001",
        {
            "mision": "Medir y mejorar la calidad de las atenciones.",
            "funciones_principales": ["Evaluar muestras de atenciones", "Proponer planes de mejora"],
            "responsabilidades": ["Confiabilidad de los reportes de calidad"],
            "competencias_blandas": ["Pensamiento analítico", "Objetividad"],
            "requisitos_minimos": ["Bachiller en Ingeniería Industrial, Psicología o afines"],
            "requisitos_deseables": ["Manejo de Excel avanzado o Power BI"],
        },
        [("MAP-CON-03", "responsable")],
    ),
]


def borrar(db, tenant_id: uuid.UUID) -> None:
    for modelo in (PuestoProceso, PuestoMOF, LoteImportacion):
        db.execute(delete(modelo).where(modelo.tenant_id == tenant_id))
    db.execute(Puesto.__table__.update().where(Puesto.tenant_id == tenant_id).values(reporta_a_puesto_id=None))
    db.execute(delete(Puesto).where(Puesto.tenant_id == tenant_id))
    db.execute(delete(ProcesoMapro).where(ProcesoMapro.tenant_id == tenant_id))
    db.execute(Area.__table__.update().where(Area.tenant_id == tenant_id).values(area_padre_id=None))
    db.execute(delete(Area).where(Area.tenant_id == tenant_id))
    db.commit()


def sembrar(db, tenant_id: uuid.UUID) -> dict:
    if db.scalar(select(Puesto.id).where(Puesto.tenant_id == tenant_id)):
        return {"omitido": True, "motivo": "El tenant ya tiene puestos. Use --reset para volver a sembrar."}

    procesos = {}
    for codigo, nombre, desc in PROCESOS:
        procesos[codigo] = service.crear_proceso(db, tenant_id, ProcesoCreate(codigo=codigo, nombre=nombre, descripcion=desc)).id

    areas = {}
    for nombre, tipo, padre in AREAS:
        areas[nombre] = service.crear_area(
            db, tenant_id, AreaCreate(nombre=nombre, tipo=tipo, area_padre_id=areas.get(padre))
        ).id

    puestos = {}
    for codigo, nombre, area, jefe, mof, vinculos in PUESTOS:
        puestos[codigo] = service.crear_puesto(
            db,
            tenant_id,
            PuestoCreate(
                codigo=codigo,
                nombre=nombre,
                area_id=areas[area],
                reporta_a_puesto_id=puestos.get(jefe),
                mof=MOFIn(**mof),
                procesos=[ProcesoVinculo(proceso_id=procesos[c], rol=r) for c, r in vinculos],
            ),
        )["id"]
    return {"procesos": len(procesos), "areas": len(areas), "puestos": len(puestos)}


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--tenant", type=uuid.UUID, default=settings.dev_tenant_id)
    parser.add_argument("--reset", action="store_true")
    args = parser.parse_args()
    with SessionLocal() as db:
        if args.reset:
            borrar(db, args.tenant)
        print(f"tenant {args.tenant}:", sembrar(db, args.tenant))


if __name__ == "__main__":
    main()
