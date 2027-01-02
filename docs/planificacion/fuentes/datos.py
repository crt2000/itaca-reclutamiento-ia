"""Datos únicos del plan: de aquí salen el Gantt (Excel) y la guía por desarrollador (PDF).

Para cambiar una tarea, edítala aquí y vuelve a ejecutar generar.py.
"""

EQUIPO = {
    "Diego": "Backend · acceso, seguridad, auditoría y motor de evaluación",
    "Dandy": "Backend · puestos/MOF, importación, convocatorias y extracción de CV",
    "Isabel": "Frontend · acceso, integración, paneles GDH y gerente · coordina y consolida",
    "Dayana": "Frontend · puestos/MOF, solicitud de personal y portal del postulante",
    "Edu": "Frontend · organigrama, seguimiento del postulante, configuración e indicadores",
}

# Revisión cruzada: quién revisa el trabajo de quién (reemplaza al líder full stack).
REVISOR = {"Diego": "Dandy", "Dandy": "Diego", "Isabel": "Dayana", "Dayana": "Edu", "Edu": "Isabel"}

SEMANAS = [
    # n, fechas, fase de Ítaca, nombre de nuestra semana
    (1, "2–8 nov", "Diagnóstico", "Comprender el reto, usuarios y objetivos"),
    (2, "9–15 nov", "Desarrollo", "Plan de acción y arquitectura base"),
    (3, "16–22 nov", "Desarrollo", "Acceso multiempresa y seguridad (auth_tenant)"),
    (4, "23–29 nov", "Desarrollo", "Puestos y manuales de funciones (org_chart 1)"),
    (5, "30 nov–6 dic", "Desarrollo", "Organigrama, importación y auditoría (org_chart 2)"),
    (6, "7–13 dic", "Desarrollo", "Cierre de Fase 1 (atraso) + solicitud de personal y convocatoria"),
    (7, "14–20 dic", "Desarrollo", "Convocatoria publicada y postulación desde el celular"),
    (8, "21–27 dic", "Desarrollo", "Pre-filtro con IA explicable y revisión de GDH"),
    (9, "28 dic–3 ene", "Validación", "Informe por candidato, panel del gerente e indicadores"),
    (10, "4–10 ene", "Validación", "Piloto con 2 o 3 unidades del ecosistema"),
    (11, "11–17 ene", "Evaluación", "Ajustes, auditoría técnica y documentación"),
    (12, "18–24 ene", "Evaluación", "Presentación al Directorio y entrega (handover)"),
]
SEMANA_ACTUAL = 6

# Barras del Gantt general: (bloque, inicio, fin, responsables, estado)
# estado: hecho | atraso | plan | condicionado | hito
GANTT = [
    ("Fases de Ítaca", None, None, None, None),
    ("Diagnóstico", 1, 1, "Todos", "hecho"),
    ("Desarrollo de la primera versión", 2, 8, "Todos", "plan"),
    ("Validación (pruebas y ajustes)", 9, 10, "Todos", "plan"),
    ("Evaluación (resultados y siguientes pasos)", 11, 12, "Todos", "plan"),
    ("Fase 1 del reto · Arquitectura organizacional", None, None, None, None),
    ("Plan de acción y arquitectura", 2, 2, "Todos", "hecho"),
    ("Acceso multiempresa, roles y Superadmin", 3, 3, "Diego, Isabel", "hecho"),
    ("Puestos y ficha MOF", 4, 4, "Dandy, Dayana", "hecho"),
    ("Organigrama, importación Excel/CSV y auditoría", 5, 5, "Dandy, Diego, Isabel, Edu", "hecho"),
    ("Integración con la API real e importación desde Word (ATRASO)", 6, 6, "Todos", "atraso"),
    ("Hito Fase 1 validado por supervisores", 6, 6, "Isabel", "hito"),
    ("Fase 2 del reto · Reclutamiento y filtro", None, None, None, None),
    ("Solicitud de personal", 6, 6, "Diego, Dayana, Edu, Isabel", "plan"),
    ("Convocatoria (redes y bolsas) revisada por GDH", 6, 7, "Dandy, Isabel", "plan"),
    ("Postulación móvil, CV y consentimiento", 7, 7, "Diego, Dayana, Edu", "plan"),
    ("Pre-filtro con puntaje y su porqué", 8, 8, "Diego, Dandy", "plan"),
    ("Bandeja de revisión humana de GDH", 8, 8, "Isabel, Dayana, Edu", "plan"),
    ("Hito: un postulante postula y GDH lo revisa", 8, 8, "Todos", "hito"),
    ("Fase 3 del reto · Informe y panel del gerente", None, None, None, None),
    ("Informe por candidato", 9, 9, "Diego, Dayana", "plan"),
    ("Panel comparativo del gerente e indicadores", 9, 9, "Isabel, Edu, Dandy", "plan"),
    ("Despliegue en la nube (entorno de pruebas)", 9, 9, "Diego, Isabel", "plan"),
    ("Hito: de la solicitud a la terna", 9, 9, "Todos", "hito"),
    ("Validación y cierre", None, None, None, None),
    ("Piloto con 2 o 3 unidades", 10, 10, "Todos", "plan"),
    ("Fase avanzada: DISC licenciado y video (solo transcripción)", 10, 11, "Diego, Dandy", "condicionado"),
    ("Ajustes, auditoría técnica, documentación y manuales", 11, 11, "Todos", "plan"),
    ("Presentación al Directorio y handover", 12, 12, "Todos", "hito"),
]

# Tareas. estado: hecho | parcial | atraso | pendiente.  prioridad: 1 atraso, 2 nuevo, 3 si hay tiempo.
# Cada tarea: id, semana, resp, tarea, como, porque, entregable, estado, prioridad
T = []


def t(id, sem, resp, tarea, como="", porque="", entregable="", estado="pendiente", prioridad=2):
    T.append(dict(id=id, semana=sem, resp=resp, tarea=tarea, como=como, porque=porque,
                  entregable=entregable, estado=estado, prioridad=prioridad))


# ---------------- Semanas 1 a 5 (lo hecho) ----------------
t("S1-1", 1, "Todos", "Inducción al ecosistema y análisis del reto de GDH", estado="hecho",
  entregable="Comprensión del flujo actual")
t("S2-1", 2, "Todos", "Plan de acción (13 nov) y acuerdos de tecnología", estado="hecho",
  entregable="Documento del plan de acción")
t("S2-2", 2, "Diego", "Diseño del esquema multiempresa (tenant_id)", estado="hecho")
t("S2-3", 2, "Dayana", "Arquitectura por features y design system en Flutter", estado="hecho")
t("S3-1", 3, "Diego", "Backend de acceso: JWT, cinco roles, empresas, usuarios, licencias, herencia, consentimientos, Redis por empresa",
  estado="parcial", entregable="PR #3 (entregado 5 dic, pendiente de revisión)")
t("S3-2", 3, "Isabel", "Login, menú por rol, panel Superadmin y usuarios (con datos de ejemplo)",
  estado="hecho", entregable="PR #2 en develop")
t("S4-1", 4, "Dandy", "API de áreas, puestos, ficha MOF y procesos MAPRO con seed y pruebas",
  estado="hecho", entregable="Rama feature/org-mof-dandy")
t("S4-2", 4, "Dayana", "Formulario, listado y detalle de perfiles de puesto",
  estado="hecho", entregable="PR #1")
t("S5-1", 5, "Dandy", "Importación Excel/CSV con vista previa y exportación", estado="hecho")
t("S5-2", 5, "Diego", "Auditoría por campo y validación oficial del organigrama", estado="parcial",
  entregable="Incluido en PR #3")
t("S5-3", 5, "Isabel", "Pantallas de importación/exportación e historial; integración del organigrama con el login",
  estado="hecho", entregable="PR #2 en develop")
t("S5-4", 5, "Edu", "Organigrama interactivo y validación del gerente (librería graphview)",
  estado="hecho", entregable="Integrado en la app")
t("S5-5", 5, "Isabel", "Consolidar y enviar entregables S3–S5 a coordinadores", estado="hecho",
  entregable="Enviado 5 dic")

# ---------------- Semana 6: ATRASO (prioridad 1) ----------------
t("S6-A1", 6, "Diego", "Atender la revisión del PR #3 y fusionarlo en develop",
  como="Dandy revisa el PR (código y pruebas). Corre pytest y scripts/demo_entregables.py. Responde cada comentario con un commit. "
       "Fusiona solo con la aprobación y sin conflictos.",
  porque="Todo el frontend necesita esta API para dejar los datos de ejemplo. Mientras no esté en develop nadie puede integrar.",
  entregable="PR #3 fusionado en develop", estado="atraso", prioridad=1)
t("S6-A2", 6, "Diego", "Arranque integrado para todo el equipo: CORS para Flutter web y usuarios de prueba iguales a los del frontend",
  como="Permitir en CORS los orígenes de desarrollo (localhost de Flutter). Que bootstrap --demo cree los mismos correos de prueba "
       "(admin@grupoitaca.test, gerente@…) y las 2 empresas. Escribir en backend/README los 4 comandos para levantarlo.",
  porque="Si cada uno no puede levantar el backend en 5 minutos, la integración se retrasa otra semana.",
  entregable="README con arranque probado por otra persona", estado="atraso", prioridad=1)
t("S6-A3", 6, "Isabel", "Conectar login, sesión, empresas, usuarios y auditoría con la API real; pantalla 'Activar cuenta'",
  como="Probar con USE_MOCK=false y USE_MOCK_AUTH=false. Si un campo difiere del contrato, ajustarlo solo en auth_json.dart o "
       "auditoria_repository.dart. Quitar el encabezado X-Tenant-ID (el backend ya no lo usa). Nueva pantalla para POST /auth/activar.",
  porque="Es el atraso de la semana 3: los supervisores deben ver el login real y el aislamiento entre empresas.",
  entregable="Video corto: login real con 2 empresas y usuario invitado activado", estado="atraso", prioridad=1)
t("S6-A4", 6, "Edu", "Organigrama contra la API: estado y validación por unidad, y guardar los cambios del constructor",
  como="Leer GET /org/organigrama/estado?unidad_id=; validar con POST /org/organigrama/validar enviando la revisión; si responde 409, "
       "recargar y avisar. Guardar agregar/mover/renombrar/eliminar con la API de áreas y puestos. El gerente solo consulta y valida "
       "(la matriz del backend no le permite editar).",
  porque="Hoy la validación vive solo en la app y se pierde al cerrarla. El reto exige registro de quién cambió qué.",
  entregable="Validar en la app y verlo en el historial del backend", estado="atraso", prioridad=1)
t("S6-A5", 6, "Dayana", "Perfiles de puesto contra la API con PostgreSQL y token real",
  como="Levantar el backend integrado (S6-A2), entrar con un usuario real y crear/editar/eliminar un puesto. Mostrar los errores "
       "del backend con el formato {\"error\":{\"mensaje\"}} (hoy solo se lee 'detail').",
  porque="Es el pendiente de tu semana 4: la pantalla debe funcionar con la API, no solo con datos de ejemplo.",
  entregable="Capturas creando un puesto real y un error de validación", estado="atraso", prioridad=1)
t("S6-A6", 6, "Dandy", "Cargar los MOF reales e importar perfiles desde Word",
  como="Cargar los MOF reales con la plantilla de importación. Agregar importación de un perfil de puesto desde .docx "
       "(python-docx): leer secciones (funciones, requisitos…), mostrar vista previa y confirmar igual que con Excel.",
  porque="El reto pide importar organigramas y perfiles desde Excel o Word; hoy solo hay Excel/CSV y datos de ejemplo.",
  entregable="MOF reales en la base y endpoint de importación Word con pruebas", estado="atraso", prioridad=1)
t("S6-A7", 6, "Isabel", "Demo de la Fase 1 integrada a supervisores y pase de develop a main",
  como="Cuando A1–A5 estén en develop, grabar la demo (login real, organigrama, importación, auditoría) y pedir la validación "
       "del hito. Abrir el PR develop → main con la aprobación de un compañero.",
  porque="El hito de la Fase 1 sigue sin validación de los supervisores.",
  entregable="Correo de validación o lista de observaciones", estado="atraso", prioridad=1)

# ---------------- Semana 6: NUEVO (prioridad 2) ----------------
t("S6-N1", 6, "Diego", "API de solicitud de personal (requerimiento)",
  como="Tabla requerimientos (tenant_id, puesto_id, solicitante, motivo, cantidad, fecha_requerida, estado, perfil_version). "
       "El gerente solo pide puestos de su unidad. Estados: borrador → enviada → aprobada | observada (GDH). Auditar cada cambio.",
  porque="Fase 2 del reto: el gerente elige empresa y puesto, y el sistema carga el perfil sin redactar desde cero.",
  entregable="Endpoints + pruebas pytest + OpenAPI")
t("S6-N2", 6, "Dandy", "Generador de convocatoria a partir del perfil",
  como="Servicio con interfaz propia (para poder cambiar de proveedor de IA). Entrada: perfil MOF + datos del requerimiento. "
       "Salida: texto para redes y texto para bolsa de trabajo. Estados: borrador → en_revision → publicada. GDH puede editar.",
  porque="Fase 2 del reto: convocatoria atractiva generada del perfil, que GDH revisa antes de publicar.",
  entregable="Endpoint con 2 convocatorias de ejemplo generadas de MOF reales")
t("S6-N3", 6, "Dayana", "Pantalla 'Solicitar personal' del gerente",
  como="Elegir puesto (lista de su unidad), ver el perfil cargado en modo lectura, completar motivo, cantidad y fecha, y enviar. "
       "Reutilizar los widgets del design system y la capa de datos con mock + API.",
  porque="Es el punto de partida del proceso de selección para el gerente.",
  entregable="Capturas escritorio y móvil")
t("S6-N4", 6, "Edu", "Acción 'Solicitar personal' desde el puesto en el organigrama",
  como="En la ficha del nodo de tipo puesto, botón que abre la pantalla de Dayana con el puesto ya elegido. Solo visible para el gerente.",
  porque="El gerente piensa desde su organigrama: el atajo evita buscar el puesto otra vez.",
  entregable="Video corto del atajo")
t("S6-N5", 6, "Isabel", "Menú, permisos y bandeja GDH de solicitudes",
  como="Agregar los módulos 'Solicitudes' y 'Convocatorias' a la matriz de permisos y al menú. Bandeja para que GDH apruebe u "
       "observe una solicitud con comentario obligatorio.",
  porque="Cada rol debe ver solo lo suyo; GDH es quien controla el inicio de cada convocatoria.",
  entregable="Capturas de la bandeja por rol")

# ---------------- Semana 7 ----------------
t("S7-1", 7, "Dandy", "Publicar convocatoria con enlace público y pieza gráfica",
  como="Enlace único por convocatoria con parámetro de fuente (?f=linkedin, ?f=facebook…) para medir de dónde llegan. "
       "Pieza gráfica a partir de una plantilla con el logo y color de cada empresa.",
  porque="Permite medir qué fuentes traen mejores candidatos (indicador de la Fase 3).",
  entregable="Convocatoria publicada y su imagen")
t("S7-2", 7, "Diego", "API pública de postulación",
  como="Sin login: datos personales, CV (PDF o DOCX, máximo 5 MB, validando el tipo real del archivo), respuestas a las "
       "preguntas del puesto y consentimiento obligatorio con su versión. Devuelve un código de seguimiento. Límite de envíos por IP con Redis.",
  porque="Fase 2 del reto: formulario móvil con CV y consentimiento para el tratamiento de datos.",
  entregable="Endpoints + pruebas, incluida una postulación sin consentimiento (debe rechazarse)")
t("S7-3", 7, "Dayana", "Portal móvil del postulante",
  como="Ver la oferta, formulario corto por pasos, subir CV, responder preguntas, aceptar el consentimiento y ver la confirmación "
       "con su código. Diseñado primero para celular.",
  porque="Los postulantes postulan desde el celular; si es largo o confuso, abandonan.",
  entregable="Video postulando desde un celular")
t("S7-4", 7, "Edu", "Seguimiento de la postulación",
  como="Pantalla pública con el código: línea de tiempo de estados (recibida, en revisión, entrevista, finalizada). "
       "Sin mostrar puntajes ni comentarios internos.",
  porque="El reto exige mantener informado al postulante del estado de su postulación.",
  entregable="Capturas de cada estado")
t("S7-5", 7, "Isabel", "Bandeja GDH de convocatorias y pruebas automáticas en GitHub",
  como="Ver, editar el texto, aprobar y publicar; copiar el enlace por canal. Configurar GitHub Actions: flutter analyze y "
       "flutter test en cada PR (Diego agrega pytest).",
  porque="GDH revisa antes de publicar. Las pruebas automáticas evitan que un merge rompa lo que ya funciona.",
  entregable="Bandeja funcionando y PR con las verificaciones en verde")
t("S7-6", 7, "Diego", "Pruebas del backend en GitHub Actions", como="pytest con PostgreSQL y Redis como servicios del workflow.",
  porque="Que ningún PR entre a develop con pruebas fallando.", entregable="Workflow en verde")

# ---------------- Semana 8 ----------------
t("S8-1", 8, "Dandy", "Lectura de CV a datos estructurados",
  como="Extraer texto (pypdf / python-docx) y pedir a la IA un JSON con experiencia, formación y conocimientos. El texto del CV "
       "se trata siempre como dato, nunca como instrucción; se ignoran órdenes escondidas.",
  porque="El pre-filtro necesita datos comparables, y un CV no debe poder manipular la evaluación.",
  entregable="Pruebas con 5–10 CV anonimizados, incluido uno con texto oculto")
t("S8-2", 8, "Diego", "Motor de puntaje explicable",
  como="Rúbrica por requisito del perfil: los mínimos marcan 'cumple / no cumple', los deseables suman. Puntaje 0–100 con el porqué "
       "de cada criterio. Guardar versión de la rúbrica y del modelo usado. Nunca cambiar el estado a descartado automáticamente.",
  porque="El reto pide puntaje con su porqué, y que ningún candidato se descarte sin revisión de una persona de GDH.",
  entregable="Endpoint de evaluación + pruebas")
t("S8-3", 8, "Isabel", "Bandeja GDH de candidatos por convocatoria",
  como="Lista con puntaje y explicación, filtros y orden. Acción 'pasa / no pasa' con comentario obligatorio; queda en la auditoría.",
  porque="La decisión es humana: la IA solo ordena y explica.",
  entregable="Video de una revisión completa")
t("S8-4", 8, "Dayana", "Detalle del candidato",
  como="CV, datos, respuestas y desglose del puntaje por requisito.", porque="GDH necesita ver la evidencia de cada puntaje.",
  entregable="Capturas escritorio y móvil")
t("S8-5", 8, "Edu", "Configuración del puesto para la selección",
  como="Pantalla para GDH: preguntas específicas del puesto y peso de cada requisito deseable.",
  porque="Cada empresa y puesto tiene criterios distintos (impacto transversal pedido por el Director).",
  entregable="Capturas y datos guardados en la API")

# ---------------- Semana 9 ----------------
t("S9-1", 9, "Diego", "Informe por candidato",
  como="Cumplimiento del perfil, fortalezas, aspectos a explorar en la entrevista y nivel de correspondencia, generado a partir de "
       "datos ya calculados. Exportar a PDF.", porque="Fase 3 del reto.", entregable="Informe de 2 candidatos de prueba")
t("S9-2", 9, "Dandy", "Indicadores y terna",
  como="Postulantes por convocatoria, tiempo hasta la terna, fuentes con mejores candidatos. Endpoint para marcar a quiénes entrevistar.",
  porque="Fase 3 del reto.", entregable="Endpoints + pruebas")
t("S9-3", 9, "Isabel", "Panel del gerente",
  como="Comparar candidatos lado a lado, ordenar, abrir CV e informe y seleccionar a quiénes entrevistar.",
  porque="Reemplaza las notas sueltas y la memoria con información comparable.", entregable="Video del panel")
t("S9-4", 9, "Dayana", "Vista del informe por candidato", como="Lectura clara en pantalla y botón de descarga PDF.",
  porque="El gerente lo usa para preparar la entrevista.", entregable="Capturas")
t("S9-5", 9, "Edu", "Tablero de indicadores", como="Gráficos simples por convocatoria y por fuente.",
  porque="GDH y gerentes miden el proceso.", entregable="Capturas")
t("S9-6", 9, "Diego", "Despliegue en la nube (entorno de pruebas)",
  como="Backend en contenedor, PostgreSQL y Redis gestionados, app web publicada. Secretos solo en el proveedor, nunca en el repositorio.",
  porque="El piloto de la semana 10 necesita una dirección web, no la PC de alguien.", entregable="URL del entorno de pruebas")

# ---------------- Semana 10 ----------------
t("S10-1", 10, "Isabel", "Organizar el piloto con 2 o 3 unidades",
  como="Guion de pruebas por rol, agenda con gerentes y GDH, registro de hallazgos (gravedad, pantalla, quién lo reporta).",
  porque="Fase de validación de Ítaca.", entregable="Reporte del piloto")
t("S10-2", 10, "Dandy", "Calibrar el puntaje con el criterio de GDH",
  como="Comparar el orden de la IA con el orden que da GDH a los mismos CV y ajustar pesos y textos.",
  porque="Validar que la herramienta ayuda y no sesga.", entregable="Tabla de comparación")
t("S10-3", 10, "Diego", "Pruebas de aislamiento y seguridad en el entorno de pruebas",
  como="Repetir el script de aislamiento entre empresas en la nube y revisar accesos públicos.", porque="Datos personales de postulantes.",
  entregable="Evidencia de aislamiento")
t("S10-4", 10, "Dayana", "Corregir hallazgos de usabilidad (postulante y puestos)", porque="Resultado del piloto.",
  entregable="Hallazgos cerrados")
t("S10-5", 10, "Edu", "Corregir hallazgos de usabilidad (organigrama, seguimiento, indicadores)", porque="Resultado del piloto.",
  entregable="Hallazgos cerrados")
t("S10-6", 10, "Diego", "Fase avanzada: integrar resultados DISC de la herramienta licenciada",
  como="Solo si Ítaca entrega acceso a su herramienta: importar resultados y mostrarlos en el informe. No se reproduce el test.",
  porque="El reto pide integrar una herramienta licenciada.", entregable="Resultado DISC visible en el informe", prioridad=3)

# ---------------- Semana 11 ----------------
t("S11-1", 11, "Todos", "Cerrar ajustes del piloto", entregable="Lista de hallazgos en cero críticos")
t("S11-2", 11, "Diego", "Auditoría técnica y documentación de la API",
  como="Revisar secretos, dependencias, permisos por endpoint y deuda técnica. Documentar despliegue y respaldo.",
  porque="Cierre y transferencia del track técnico.", entregable="Documento de auditoría técnica")
t("S11-3", 11, "Isabel", "Manuales de usuario por rol",
  como="Una página por rol con capturas: Superadmin, Admin, Gerente, GDH, Postulante. Cada frontend escribe su módulo.",
  porque="La solución se debe poder usar sin el equipo.", entregable="Manuales en PDF")
t("S11-4", 11, "Dandy", "Fase avanzada: video breve, analizando solo la transcripción",
  como="Solo contenido, claridad y estructura de la respuesta. Nunca rostro, gestos, voz ni emociones.",
  porque="Opcional en el reto, con límites éticos explícitos.", entregable="Prototipo", prioridad=3)

# ---------------- Semana 12 ----------------
t("S12-1", 12, "Isabel", "Presentación al Directorio y retroalimentación",
  como="Demo de punta a punta con una convocatoria del piloto. Cada integrante presenta su parte.", entregable="Presentación")
t("S12-2", 12, "Todos", "Entrega (handover): repositorio, documentación, despliegue y siguientes pasos",
  entregable="Acta de entrega")

INSUMOS = [
    ("Matriz de permisos por rol validada por GDH", 6, "Pendiente"),
    ("Archivos Excel/CSV de los organigramas actuales", 6, "Pendiente"),
    ("Perfiles de puesto en Word (para probar la importación)", 6, "Pendiente"),
    ("Logos, colores y ejemplos de publicaciones de las empresas piloto", 7, "Pendiente"),
    ("Créditos o llave de API del proveedor de IA", 7, "Pendiente"),
    ("5 a 10 CV anonimizados o ficticios y convocatorias anteriores", 8, "Pendiente"),
    ("Formatos actuales de informe y de terna", 9, "Pendiente"),
    ("Credenciales de nube o servidor para el entorno de pruebas", 9, "Pendiente"),
    ("Agenda con 2 o 3 gerentes y GDH para el piloto", 10, "Pendiente"),
    ("Acceso a la herramienta DISC licenciada (fase avanzada)", 10, "Pendiente"),
]
