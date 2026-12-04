# Backend · HUB Ítaca

FastAPI + SQLAlchemy 2 + Alembic + PostgreSQL (según la propuesta v4.1, sección 10).
Monolito modular: cada dominio vive en `app/modules/<modulo>/` con modelos, schemas, repositorio, servicio y router.

| Módulo | Responsable | Estado |
|---|---|---|
| `org_mof` (áreas, puestos, MOF, MAPRO, importación/exportación) | Dandy | listo (Sem. 4 y 5) |
| `auth_tenant` (login JWT, roles, empresas) | Diego | en otra rama |

## Ejecutar en local

Requiere Python 3.12. En PowerShell, desde `backend/`:

```powershell
py -3.12 -m venv .venv
.venv\Scripts\activate
pip install -r requirements-dev.txt
copy .env.example .env
```

Base de datos: con Docker, `docker compose up -d` levanta PostgreSQL (usuario/clave `itaca`). Sin Docker, poner en `.env` `DATABASE_URL=sqlite:///./itaca_dev.db`.

```powershell
alembic upgrade heads
python -m app.seed
uvicorn app.main:app --reload
```

- Documentación interactiva (Swagger): http://localhost:8000/docs
- Contrato con ejemplos JSON: [`docs/org_mof/CONTRATO_API.md`](../docs/org_mof/CONTRATO_API.md)
- Pruebas: `pytest`
- Regenerar los archivos de `entregas/`: `python scripts/generar_entregables.py`

## Multiempresa

- Todas las tablas llevan `tenant_id` y todas las consultas filtran por él.
- Las relaciones usan claves foráneas compuestas `(tenant_id, id)`: la base de datos rechaza que un registro de una empresa apunte a uno de otra.
- **Mientras no exista el login**, `app/core/tenant.py` devuelve un tenant de prueba fijo (`DEV_TENANT_ID`). En desarrollo se puede enviar `X-Tenant-ID` para simular otra empresa (`ALLOW_TENANT_HEADER=true`; en producción `false`).

## Integración con `auth_tenant` (Diego)

1. En `app/core/tenant.py`, reemplazar `get_tenant_id` y `get_user_id` para que lean `tenant_id` y `user_id` del JWT. Ningún otro archivo de `org_mof` cambia.
2. Migraciones: la de este módulo tiene `branch_labels=("org_mof",)`. Si las migraciones de Diego crean otra raíz, ejecutar `alembic merge heads -m "integrar auth y org"`. Después se puede añadir la FK de `tenant_id` hacia `tenants.id`.
3. Auditoría (Sem. 5): todas las altas, ediciones y bajas de áreas y puestos pasan por `app/modules/org_mof/service.py` (y la importación por `import_export._aplicar`). Ahí se registra cada cambio antes del `commit`.
4. Permisos por rol: proteger los routers de `org_mof` con la dependencia de roles cuando exista (GTH mantiene organigrama, MOF y MAPRO según la propuesta).
