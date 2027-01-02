# HUB Ítaca — Entregas 1 y 2: integración Backend

## Alcance y decisiones

- Se preserva el contrato de Isabel (`CONTRATO_API_FRONT.md`), el prefijo `/api/v1`, formatos de paginación y errores. Se añaden endpoints que el contrato no definió. Confirmar con Isabel/Edu el mapeo de Flutter (no se cambia el frontend en este parche).
- Catálogos `roles`, `permissions`, `role_permissions` y `configuracion_base` son globales; `tenants.id` es la raíz. Datos empresariales con UUID `tenant_id`, FKs compuestas donde corresponden; los 6 modelos previos se vinculan a `tenants`. Correo global, normalizado y único porque login no recibe empresa. Un usuario tiene un rol; el gerente puede asignarse a una unidad raíz del tenant mediante `unidad_id` opcional al invitar/editar; sin unidad no puede consultar o validar el organigrama.
- Roles y permisos fijos, según matriz propuesta. Admin y GDH editan, gerente consulta y valida su unidad, Superadmin opera el catálogo y gestión global. El catálogo MAPRO de una empresa puede consultarse por sus gerentes. Usuario de otra empresa no se revela.
- Licencia actual única por empresa; fechas inclusivas para vigencia, `fin > inicio`. El RUC se valida por formato acordado, no contra SUNAT. Cuentas pendientes de activación cuentan para cupos. No se cambia el RUC real mediante los datos demo.
- Access token 900 s; refresh 7 días desde login (sin prórroga automática), rotación que invalida par anterior, logout revoca el par vigente; sesiones persistidas en SQL, hash SHA-256 del refresh, Argon2id para contraseñas. Verificación JWT HS256, exp, iat, issuer, audience, tipo y UUID; chequeo de sesión/usuario/rol/licencia en cada petición protegida. Nunca usar secreto de demo en producción.
- Middleware valida JWT; dependencia autentica y determina `tenant_id`; autorización por permiso, filtros explícitos y criterio ORM adicional para sesiones autenticadas. `X-Tenant-ID` ya no se usa. Las FKs garantizan integridad, no aislamiento de SELECT por sí mismas. La defensa ORM no constituye RLS de PostgreSQL ni controla conexiones SQL directas, código externo o credenciales de administrador de BD.
- La herencia profunda combina JSON: base → empresa → puesto; claves omitidas heredan, listas y escalares se reemplazan, `{ "valor": {} }` elimina sobreescrituras de ese nivel (restaura herencia). La versión devuelta corresponde a la plantilla global; no se incluyen preguntas DISC reales sin aprobación. El consentimiento registra finalidad, versión, aceptación/rechazo y fecha, con usuario/tenant autenticados. No sustituye una política de privacidad validada.
- Redis base: `TenantRedis(tenant_id)` crea claves `tenant:{uuid}:{namespace}:{key}`, operaciones JSON y TTL; el tenant debe derivar de la identidad validada, nunca de parámetros no autorizados. No es aislamiento criptográfico ni índice vectorial. Las sesiones se mantienen en SQL para revocación persistente; Redis no es fuente de verdad de permisos.
- Auditoría HTTP de altas/bajas/ediciones de áreas y puestos (incluye MOF y vínculos MAPRO) y confirmación de importaciones. Un registro por campo cambiado; valores de relaciones se representan mediante identificadores reales, listas separadas por `; `. Actor, fecha UTC y nombre histórico. Las modificaciones y auditoría comparten transacción; bloqueo por tenant en PostgreSQL serializa escrituras org y validaciones. Snapshot del tenant antes y después, adecuado para alcance demo, requiere optimización para grandes organigramas. Los seeds y operaciones directas SQL de administración no son auditoría de usuario HTTP; no usar para cambios normales. Los registros de auditoría no tienen endpoints de edición/eliminación.
- Validación por unidad raíz, revisión obligatoria para evitar aprobar una versión obsoleta. Modificaciones en una unidad invalidan esa unidad; al mover elementos se consideran unidades origen y destino. El organigrama existente sigue devolviendo el árbol (array); el estado se consulta aparte. Nombre/fecha del validador en historial y UUID/fecha en estado; al regresar a borrador, se limpia aprobación actual, se conserva historial.

## Endpoints adicionales al contrato

Todos bajo `/api/v1` salvo `/health` y `/docs`. Bearer en todos excepto login, refresh, logout y activar. Los endpoints existentes se conservan.

| Método | Ruta | Cuerpo / notas |
|---|---|---|
| POST | `/auth/activar` | `{"token":"...","password":"..."}`; token de un solo uso 24 h, 204. Contraseña 12–128 caracteres. |
| GET | `/auth/me` | Usuario actual (incluye `unidad_id` opcional). |
| GET | `/configuracion/base` | Superadmin; catálogo global. |
| PUT | `/configuracion/base/{clave}` | `{"valor":{"escala":{"min":1,"max":5}}}`; Superadmin. |
| PUT | `/configuracion/empresa/{clave}` | `{"valor":{"escala":{"max":10}}}`; admin propio. |
| PUT | `/configuracion/puestos/{puesto_id}/{clave}` | Misma estructura, admin propio. |
| GET | `/configuracion/efectiva/{clave}?puesto_id=` | Respuesta `{"clave":"disc","version":1,"valor":{...}}`; puesto opcional. |
| POST | `/consentimientos` | `{"finalidad":"Evaluación","version":"demo-v1","aceptado":true}`; postulante autenticado, 201. |
| GET | `/consentimientos` | Historial propio paginado. |
| GET | `/org/organigrama/estado?unidad_id=1` | `{"unidad_id":1,"estado":"borrador","validado_por":null,"validado_en":null,"revision":1}`. |
| POST | `/org/organigrama/validar` | `{"unidad_id":1,"revision":1}`; solo gerente asignado; 409 si cambió revisión, 404 si unidad no pertenece al ámbito. |

En `POST /usuarios`, `PATCH /usuarios/{id}` se admite `unidad_id` adicional para el gerente; validar que sea una unidad raíz propia. Para revisión del organigrama, consultar estado, obtener árbol y comprobar que la revisión se mantiene antes de enviar validación; si 409, recargar.

## Invitaciones y cuentas

`POST /tenants/{id}/administrador` y `POST /usuarios` crean usuario e invitación. El token no se devuelve en la respuesta, solo se almacena su hash. En demo sin SMTP se escribe en `.local_invitations/<uuid>.json`, ignorado; usarlo localmente en Swagger `auth/activar`. En configuración real, SMTP STARTTLS envía código de activación, no contraseña; configurar SMTP_HOST/PORT/USER/PASSWORD/FROM y UI/canal autorizado. SMTP no comprobado en este entorno, y antes de producción conviene implementar cola/outbox transaccional, reenvío y recuperación, límites de intentos, TLS, CORS específicos, ACL/TLS Redis, roles de BD de mínimos privilegios/RLS, cifrado de información sensible y revisión de privacidad. No publicar credenciales ni usar datos demo en producción.

## Migraciones

`org_mof_0001` → `auth_tenant_0001` → `org_audit_0001`. No se reescribe la migración existente. En base anterior con los UUID demo previstos, se registra el tenant demo sin eliminar datos; si detecta otro tenant histórico se detiene antes de crear tablas para solicitar un mapeo autorizado. La revisión requiere migración online (backup primero). Downgrade elimina datos nuevos; no usar para solucionar problemas rutinarios. `bootstrap --demo` conserva los datos ya existentes de A. `bootstrap --production` pide dos cuentas Superadmin autorizadas (no crea tenants demo, no inventa credenciales reales).

## Pruebas y alcance de verificación

- Las 32 pruebas originales mantienen las aserciones, con fixtures que generan tenants/licencias y login real. Nuevas pruebas de JWT, RBAC, activación, licencias, aislamiento, revocación, consentimientos, herencia, namespace y auditoría/validación.
- En entorno de preparación: Python 3.13 / SQLite; migración desde base con seed, preservación de filas y verificación de FKs; API en Uvicorn con datos demo. Redis probado con doble de prueba (no servidor) hasta ejecutar el script real. PostgreSQL, Docker Desktop Windows, Redis real y Flutter requieren comprobación en el equipo destino. No afirmar aprobación de supervisores, ni seguridad de producción sin revisión.
- `python scripts/demo_entregables.py` verifica HTTP A/B, intenta leer/editar/eliminar con token B, comprueba 404 y A sin cambios, comprueba namespaces con Redis real, valida por gerente, edita puesto y verifica auditoría y retorno a borrador. Deja un puesto de prueba en B y eventos de auditoría; restaura nombre editado si termina correctamente. No usar en BD de producción. `--sin-redis` solo diagnóstico local, no evidencia de Redis.
- Capturar resultados reales del script y Swagger; no subir `.env`, `.local_demo_credentials.json`, `.local_invitations/`, backups ni tokens. Compartir con supervisores solo evidencias demo sanitizadas.
