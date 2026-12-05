# Contrato API que espera el frontend · `auth_tenant` y auditoría

**De:** Isabel (Frontend) · **Para:** Diego (Backend) · Semanas 3 y 5
**Estado:** propuesta. El frontend ya funciona contra este contrato con datos de ejemplo
(`frontend/root_crew_mof/lib/mock_backend/`). Si cambias algo, avísame y ajusto el mapeo en un solo archivo
(`lib/features/auth_tenant/data/auth_json.dart` o `lib/features/audit/data/auditoria_repository.dart`).

Convenciones (las mismas del módulo `org_mof` de Dandy):

- Prefijo `/api/v1`. JSON en `snake_case`. Fechas ISO 8601 en UTC (`2026-12-04T15:20:00Z`); fechas sin hora `YYYY-MM-DD`.
- Listados paginados: `{ "items": [...], "total": 0, "page": 1, "size": 20, "pages": 0 }` con `?page=&size=` (máx. 100).
- Errores: `{ "error": { "codigo": "...", "mensaje": "texto para el usuario", "detalles": [...] } }`.
  El frontend muestra `mensaje` tal cual, así que debe estar en español y ser claro.
- Todas las rutas (salvo `auth/login`, `auth/refresh` y `auth/logout`) exigen `Authorization: Bearer <access_token>`.
  **La empresa sale siempre del token**, nunca de un parámetro. Un registro de otra empresa responde **404** (no 403),
  para no revelar que existe.

| Código | Cuándo | Qué hace el frontend |
|---|---|---|
| 401 | Token ausente, inválido o vencido | Cierra la sesión y muestra "Tu sesión venció" en el login |
| 403 | El rol no puede usar esa ruta | Muestra "No tienes permiso…" |
| 404 | No existe o es de otra empresa | Muestra el `mensaje` |
| 409 | Duplicado / límite de licencia | Muestra el `mensaje` dentro del formulario |
| 422 | Validación | Muestra el `mensaje` dentro del formulario |

---

## 1. Autenticación

### `POST /api/v1/auth/login`
```json
{ "email": "admin@grupoitaca.test", "password": "••••••" }
```
El frontend envía el correo en minúsculas y sin espacios.

**200**
```json
{
  "access_token": "eyJ...",
  "refresh_token": "eyJ...",
  "token_type": "bearer",
  "expires_in": 900,
  "usuario": {
    "id": "u-a-01",
    "nombre": "Carla Mendoza",
    "email": "admin@grupoitaca.test",
    "rol": "admin_empresa",
    "tenant_id": "11111111-1111-1111-1111-111111111111",
    "activo": true,
    "ultimo_acceso": "2026-12-04T15:20:00Z"
  },
  "tenant": { "id": "11111111-1111-1111-1111-111111111111", "nombre": "Grupo Ítaca" }
}
```
- `expires_in`: segundos de vida del access token. El frontend lo renueva solo al 80 % de su vida.
- El JWT debe llevar `user_id`, `tenant_id` y `rol` (lo pide el plan).
- **401** `"Correo o contraseña incorrectos."` — el mismo mensaje si el correo no existe (no revelar correos registrados).
- **403** usuario desactivado, empresa suspendida o licencia vencida (con un mensaje que diga qué hacer).

### `POST /api/v1/auth/refresh`
```json
{ "refresh_token": "eyJ..." }
```
**200**: igual que el login. Recomendado: **rotar** el refresh token (el anterior deja de servir).
**401** si el refresh venció, fue revocado o el usuario fue desactivado.

### `POST /api/v1/auth/logout`
```json
{ "refresh_token": "eyJ..." }
```
**204**. Revoca ese refresh token y su access token.

Roles (`rol`): `superadmin`, `admin_empresa`, `gerente_unidad`, `analista_gdh`, `postulante`.

---

## 2. Empresas (solo `superadmin`)

Objeto **Empresa**:
```json
{
  "id": "22222222-2222-2222-2222-222222222222",
  "nombre": "Andina Retail",
  "ruc": "20509876543",
  "activa": true,
  "administrador": { "id": "u-b-01", "nombre": "Pedro Huamán", "email": "admin@andinaretail.test" },
  "licencia": { "plan": "basico", "max_usuarios": 5, "inicio": "2026-03-01", "fin": "2026-12-20" },
  "usuarios_activos": 3,
  "created_at": "2026-11-20T14:00:00Z"
}
```
`administrador` y `licencia` pueden ser `null`. `plan`: `basico` | `profesional` | `empresarial`.
No incluir en el listado la empresa interna de la plataforma (la del Superadmin).

| Método y ruta | Cuerpo | Respuesta |
|---|---|---|
| `GET /api/v1/tenants?q=&page=&size=` | — | Página de Empresa (`q` busca en nombre y RUC) |
| `POST /api/v1/tenants` | `{ "nombre", "ruc" }` | **201** Empresa · 409 RUC repetido · 422 RUC inválido |
| `POST /api/v1/tenants/{id}/administrador` | `{ "nombre", "email" }` | **201** Empresa actualizada · 409 correo repetido |
| `PUT /api/v1/tenants/{id}/licencia` | `{ "plan", "max_usuarios", "inicio", "fin" }` | **200** Empresa · 422 si `fin <= inicio` o `max_usuarios` < usuarios activos |

RUC: 11 dígitos que empiezan con 10, 15, 17 o 20. Asignar administrador crea un usuario `admin_empresa` en esa
empresa; el backend le envía su acceso por correo (el frontend no maneja contraseñas de otros).

---

## 3. Usuarios de la empresa (solo `admin_empresa`)

Objeto **Usuario**: el mismo de `usuario` en el login.

| Método y ruta | Cuerpo | Respuesta |
|---|---|---|
| `GET /api/v1/usuarios?q=&rol=&page=&size=` | — | Página de Usuario de **su** empresa (`q` busca en nombre y correo) |
| `POST /api/v1/usuarios` | `{ "nombre", "email", "rol" }` | **201** Usuario · 409 correo repetido o licencia llena · 403 rol no asignable |
| `PATCH /api/v1/usuarios/{id}` | `{ "rol"? , "activo"? }` | **200** Usuario · 404 otra empresa · 422 reglas |

Reglas que el frontend ya respeta y el backend debe aplicar igual:
- Un admin no puede asignar `superadmin`.
- Nadie puede cambiarse su propio rol ni desactivarse a sí mismo (422).
- La empresa debe conservar al menos un `admin_empresa` activo (422).
- Crear o reactivar un usuario respeta `max_usuarios` de la licencia (409).
- Desactivar un usuario revoca sus tokens (su siguiente petición da 401).

---

## 4. Auditoría del organigrama (`admin_empresa`, `gerente_unidad`)

### `GET /api/v1/org/auditoria`
Filtros (todos opcionales): `usuario` (texto en el nombre), `entidad` (`area` | `puesto` | `organigrama`),
`accion` (`crear` | `editar` | `eliminar` | `validar` | `importar`), `desde`, `hasta` (`YYYY-MM-DD`, `hasta` incluye
todo ese día), `page`, `size`. Orden: del más reciente al más antiguo.

```json
{
  "items": [
    {
      "id": "a-005",
      "fecha": "2026-12-02T09:12:00Z",
      "usuario": { "id": "u-a-01", "nombre": "Carla Mendoza" },
      "accion": "editar",
      "entidad": "puesto",
      "entidad_id": "3",
      "entidad_nombre": "Community Manager",
      "campo": "reporta_a",
      "valor_anterior": "Analista de Contenidos",
      "valor_nuevo": "Jefe de Marketing"
    }
  ],
  "total": 15, "page": 1, "size": 25, "pages": 1
}
```
- Una edición genera **un registro por campo** cambiado. En altas y bajas `campo` es `null`.
- Las listas (funciones, requisitos…) se guardan como texto separado por `; ` (igual que la plantilla de importación).
- Validar el organigrama: `accion: "validar"`, `entidad: "organigrama"`, `campo: "estado"`, `borrador` → `validado`.
  Un cambio posterior registra `validado` → `borrador`.
- Confirmar una importación: `accion: "importar"`, `entidad: "organigrama"`, `entidad_nombre`: nombre del archivo.

---

## 5. Matriz de permisos del frontend (propuesta para validar con GDH)

Qué secciones del menú ve cada rol (`lib/features/auth_tenant/domain/entities/rol.dart`). El backend debe proteger
las mismas rutas; el menú solo evita mostrar opciones que no se pueden usar.

| Sección | Superadmin | Admin Empresa | Gerente | Analista GDH | Postulante |
|---|:-:|:-:|:-:|:-:|:-:|
| Empresas (panel Superadmin) | ✅ | | | | |
| Usuarios y roles | | ✅ | | | |
| Puestos / MOF | | ✅ | ✅ | ✅ | |
| Organigrama | | ✅ | ✅ (valida) | ✅ | |
| Importar / exportar | | ✅ | | ✅ | |
| Historial de auditoría | | ✅ | ✅ | | |
| Mi postulación | | | | | ✅ |
