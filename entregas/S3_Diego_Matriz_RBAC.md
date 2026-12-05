# Entrega 1 · Matriz RBAC propuesta

**Estado:** implementación técnica para revisión de GDH y supervisores, no aprobación institucional. Denegación por defecto. Los cinco roles son un catálogo global, no asignaciones entre tenants. Cada permiso está en `permissions` y `role_permissions`.

| Permiso / acción | Superadmin | Admin empresa | Gerente unidad | Analista GDH | Postulante |
|---|:---:|:---:|:---:|:---:|:---:|
| `tenants.manage`: listar/crear empresas, asignar admin, registrar licencia | Sí (global) | No | No | No | No |
| `users.manage`: listar/crear/editar usuarios propios | No | Sí (tenant) | No | No | No |
| `org.read`: consultar áreas, puestos, MOF, organigrama y MAPRO | No | Sí | Sí (unidad; catálogo MAPRO compartido en el tenant) | Sí | No |
| `org.write`: crear/editar/eliminar áreas, puestos, MOF y MAPRO | No | Sí | No | Sí | No |
| `org.import`: plantilla, vista previa, confirmar, exportar | No | Sí | No | Sí | No |
| `org.validate`: validar organigrama | No | No | Sí (unidad asignada) | No | No |
| `audit.read`: historial | No | Sí (tenant) | Sí (unidad asignada) | No | No |
| `config.global`: leer/editar plantillas corporativas | Sí (global) | No | No | No | No |
| `config.read`: leer configuración efectiva | No | Sí | Sí | Sí | No |
| `config.write`: sobreescribir por tenant/puesto | No | Sí | No | No | No |
| `consent.own`: registrar/consultar consentimiento propio | No | No | No | No | Sí |
| `auth/me`, cerrar sesión propia | Sí | Sí | Sí | Sí | Sí |

Restricciones adicionales: no autoedición de rol/estado, no asignación de Superadmin desde admin empresa, mínimo un admin activo, cupo de licencia (incluye cuentas invitadas activas), empresa/usuario/licencia vigentes. Usuarios de otras empresas: 404; rol insuficiente: 403; sesión ausente o inválida: 401. El Superadmin solo actúa en gestión global y no puede acceder a los recursos org_mof de una empresa. El postulante no tiene todavía endpoints de postulación (módulo posterior).
