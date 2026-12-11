# Contrato backend · S6-N1 — Requerimientos de personal

**Base:** develop `32e5d9e061b840799b5566e22b2c3f5eff58d1ef` (snapshot compartido). Revisión: Dandy. Fuentes: guía Diego S6-N1, Gantt hoja «3 Semana 6», diagrama de clases Requerimiento, UML secuencia 5 y estados, reglas RN-MT-01/02/03, RN-REQ-01/02/03, RN-ORG-10. Complementa la propuesta de Dayana (`CONTRATO_SOLICITUD_PERSONAL.md`) sin modificarla.

## Autenticación y visibilidad

Base HTTP `http://127.0.0.1:8000`, prefijo `/api/v1`. Cada ruta requiere `Authorization: Bearer <access_token>`. La identidad y empresa salen del JWT validado y la sesión activa; no enviar `tenant_id`, `solicitante_id` ni `X-Tenant-ID` para determinar el ámbito.

| Rol | Crear, editar, enviar, cancelar | Consultar | Aprobar/observar |
|---|---|---|---|
| Gerente de unidad | Solo propias, puesto de su unidad | Propias de su unidad asignada | No |
| Analista GDH | No | De su empresa desde que se enviaron (no borradores privados) | Solo enviadas |
| Admin empresa / Superadmin / Postulante | No | No | No |

RBAC: `recruitment.read`, `recruitment.request`, `recruitment.review`. Gerente y GDH usan el endpoint de historial propio de requerimientos; `/org/auditoria` conserva las entidades originales para no romper Flutter. Las escrituras usan el bloqueo de tenant existente. FKs compuestas impiden referenciar usuarios o puestos de otra empresa. No se permite eliminar físicamente una solicitud. Los puestos y unidades con solicitudes quedan referenciados, por lo que se debe inactivar en lugar de borrar; revisar esta decisión con GDH.

## Rutas

| Método y ruta (después de `/api/v1`) | Éxito | Rol |
|---|---:|---|
| `POST /requerimientos` | 201, borrador | Gerente |
| `GET /requerimientos?mias=true&page=1&size=100` | 200, paginado | Gerente / GDH |
| `GET /requerimientos/{req_id}` | 200 | Gerente / GDH |
| `PATCH /requerimientos/{req_id}` | 200 | Gerente |
| `POST /requerimientos/{req_id}/enviar` | 200 | Gerente |
| `POST /requerimientos/{req_id}/aprobar` | 200 | GDH |
| `POST /requerimientos/{req_id}/observar` | 200 | GDH |
| `POST /requerimientos/{req_id}/cancelar` | 200 | Gerente |
| `GET /requerimientos/{req_id}/historial?page=1&size=100` | 200, paginado | Gerente / GDH |

### Crear y enviar (Dayana, Edu)

Antes de solicitar, el puesto debe estar activo, pertenecer a la unidad asignada al gerente, tener ficha MOF, y su organigrama debe estar validado (RN-REQ-03, **pendiente de validación de GDH**; implementada de forma estricta por ahora). Obtener el puesto de `GET /org/puestos/{id}`. Consultar `GET /org/organigrama/estado?unidad_id=...`; el gerente puede validar con `POST /org/organigrama/validar` y la revisión actual. No validar automáticamente desde el frontend de solicitudes: es una acción explícita del gerente.

```json
{
  "puesto_id": 6,
  "motivo": "Reemplazo por incremento de carga operativa.",
  "cantidad": 1,
  "fecha_requerida": "2027-02-01",
  "perfil_version": 1
}
```

`puesto_id` entero positivo, `motivo` 10–1000 caracteres, `cantidad` entero 1–50 y fecha no pasada (fecha de negocio Perú). Estos límites complementan la guía y coinciden con el formulario de Dayana. La versión enviada es opcional/null en creación; cuando se envía, debe coincidir con la versión real, o se devuelve 409. Se guarda la versión de DB, nunca la del cliente sin verificar. Elegir IDs y fecha válidos en el entorno de prueba.

Respuesta **ejemplo ficticio** (extracto de los campos útiles al formulario; OpenAPI define el objeto completo):

```json
{
  "id": "4b8c8ec0-a41c-47bd-aed1-cd05d58104fd",
  "tenant_id": "11111111-1111-1111-1111-111111111111",
  "puesto_id": 6,
  "unidad_id": 1,
  "puesto_nombre": "Community Manager",
  "area_nombre": "Marketing Digital",
  "motivo": "Reemplazo por incremento de carga operativa.",
  "cantidad": 1,
  "fecha_requerida": "2027-02-01",
  "estado": "borrador",
  "perfil_version": 1,
  "perfil_actual_version": 1,
  "perfil_desactualizado": false,
  "solicitante_nombre": "Gerente demo",
  "comentario_gdh": null,
  "created_at": "2026-12-10T15:30:00Z"
}
```

**Diferencia con propuesta frontend:** `id` de requerimiento es UUID (string JSON), de acuerdo con el diagrama de clases oficial. `puesto_id` sigue siendo int. Flutter debe cambiar `SolicitudPersonal.id` y `SolicitudesJson.enviar` a `String`, leer UUID sin `int.tryParse`, usar IDs string también en mock y reconocer `cancelada`. El resto del contrato de crear/enviar/listar y sus campos se conserva. `POST /requerimientos/{req_id}/enviar` no requiere cuerpo. Si la creación tuvo éxito pero falla el envío, conservar el UUID del borrador y reintentar el envío sobre ese mismo ID, no crear otro registro.

### Bandeja GDH (Isabel)

`GET /requerimientos?estado=enviada&page=1&size=20` lista pendientes de GDH. También se puede filtrar por `puesto_id`. Paginación uniforme: `{"items": [...], "total": 1, "page": 1, "size": 20, "pages": 1}`. `mias=true` restringe al usuario del token; gerente ya se restringe siempre a sus solicitudes. Para GDH no usar `mias=true`.

- `POST /requerimientos/{req_id}/aprobar`: sin cuerpo, o `{"comentario_gdh":"Conforme"}` (opcional).
- `POST /requerimientos/{req_id}/observar`: `{"comentario_gdh":"Precisar duración del contrato."}` (obligatorio, no vacío ni espacios, máximo 1000).
- `PATCH /requerimientos/{req_id}` (gerente): campos parciales `motivo`, `cantidad`, `fecha_requerida`, `perfil_version`; solo borrador/observada. Si se actualiza `perfil_version`, se toma de nuevo el perfil vigente. No cambiar puesto, empresa, estado ni solicitante por PATCH. Para reenviar desde observada se usa `/enviar`; se limpia el comentario/revisor vigente, pero el historial conserva todos los cambios. El estado cancelada solo se alcanza desde borrador o enviada. Aprobada y cancelada son finales.
- `GET /requerimientos/{req_id}/historial`: registros del actor, fecha UTC, campo, valor anterior/nuevo, entidad `requerimiento` y unidad. Cada cambio se registra por campo en la misma transacción; no hay edición/borrado de auditoría.

### Consumo por Dandy (S6-N2, convocatorias)

La respuesta completa incluye `perfil_snapshot` con `puesto_id`, `puesto_nombre`, `codigo`, `estado_puesto`, `area_id`, `area_nombre`, `reporta_a_puesto_id`, `mof` (misión, funciones, responsabilidades, competencias, requisitos mínimos/deseables y versión) y `procesos` MAPRO. Además, `solicitante_id`, `revisado_por`, `revisado_en`, `enviado_en` y `updated_at`. El snapshot conserva el perfil con que se solicitó y permite reproducir la generación, incluso si se edita MOF después. `perfil_actual_version` y `perfil_desactualizado` se calculan al consultar; este último también detecta cambios de nombre/estado/área y vínculos de procesos. Si cambió antes de enviar, la API responde 409 y exige recargar y actualizar versión explícitamente. Si cambió después de enviar, el campo alerta a GDH al consultar y aprobar; la aprobación no altera el snapshot. Dandy debe consumir el requerimiento del **mismo tenant**, usar `perfil_snapshot`, mostrar el aviso a GDH y no publicar sin revisar el perfil actualizado (RN-ORG-10, publicación es S6-N2/S7-1, no implementada aquí). No se implementa proveedor IA ni convocatoria en S6-N1.

### Errores

```json
{"error":{"codigo":"conflicto","mensaje":"El perfil MOF cambió. Recarga el puesto y confirma la versión vigente.","detalles":[]}}
```

| HTTP | Situación |
|---:|---|
| 401 | JWT ausente, inválido o sesión revocada |
| 403 | Rol sin permiso / sesión no habilitada |
| 404 | UUID desconocido, solicitud fuera de ámbito, puesto de otra empresa/unidad |
| 409 | Estado inválido, MOF obsoleto, organigrama sin validar |
| 422 | Datos inválidos, puesto inactivo o sin MOF, comentario obligatorio ausente |

## Pruebas y migración

Migración `recruitment_0001` después de `org_audit_0001`; agrega tabla, índices, constraints y permisos a roles existentes. En BD nueva bootstrap completa catálogo. `pytest -v`, `alembic current`, `alembic check` y `scripts/demo_semana6.py` con Uvicorn activo. Usar solo datos demo. No usar downgrade ni borrar volúmenes en bases con datos. Las pruebas automáticas del repositorio usan SQLite aislado; validar PostgreSQL y Redis localmente antes del PR. La regla RN-REQ-03, los límites del formulario y las decisiones de visibilidad/retención se deben confirmar con Dandy/GDH.
