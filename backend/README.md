# Backend · HUB Ítaca

FastAPI + SQLAlchemy 2 + Alembic + PostgreSQL + Redis. Monolito modular: `app/modules/org_mof` y `app/modules/auth_tenant`.

## Desarrollo local (Python 3.12)

1. Crear/activar `.venv` e instalar `requirements-dev.txt`. Copiar `.env.example` a `.env` solo si no existe.
2. Configurar `DATABASE_URL` y `POSTGRES_PORT` coherentes; generar `JWT_SECRET` aleatorio de al menos 32 bytes (por ejemplo, `python -c "import secrets; print(secrets.token_urlsafe(48))"`, no publicar la salida). Establecer `DEMO_MODE=true` solo localmente.
3. `docker compose up -d postgres redis`.
4. `alembic upgrade heads` (hacer backup antes si hay datos); la cadena es `org_mof_0001 → auth_tenant_0001 → org_audit_0001`. La migración conserva datos previos del tenant demo y se detiene si hay UUID históricos sin mapeo.
5. `python -m app.modules.auth_tenant.bootstrap --demo` (crea dos empresas, cuentas y credenciales aleatorias en `.local_demo_credentials.json`, ignorado por Git; conserva el seed A existente).
6. `python -m pytest -v`; `uvicorn app.main:app --reload`; http://127.0.0.1:8000/docs.
7. En otra terminal desde `backend`: `python scripts/demo_entregables.py` y `python scripts/exportar_openapi_auth.py`.

`app.seed` se reserva para datos de demostración; el tenant debe existir. No usar `--reset` en una base con datos reales. El generador de entregables históricos de org_mof ahora usa tokens reales efímeros, no `X-Tenant-ID`; no sobrescribir archivos históricos sin coordinar con Dandy.

## Integración y seguridad

- Bearer JWT y sesión revocable; `X-Tenant-ID` ya no determina empresa. `tenant_id` de la identidad autenticada, filtros de repositorio, defensa ORM y FKs compuestas. Catálogos globales y operación de Superadmin son excepciones explícitas.
- `docs/auth_tenant/IMPLEMENTACION.md`: contrato complementario, supuestos, permisos, activación, migraciones y límites. `entregas/S3_Diego_*`, `entregas/S5_Diego_*`: documentación entregable.
- La matriz es propuesta para GDH. Validación por unidad asignada; el frontend debe usar los nuevos endpoints de estado y validación.
- DEMO_MODE nunca en producción. Para cuentas iniciales reales, configuración de secretos/SMTP y `python -m app.modules.auth_tenant.bootstrap --production` (correos institucionales autorizados). No enviar credenciales por chat ni subir `.env`, buzón local o tokens al repo.
- Swagger / OpenAPI: `http://127.0.0.1:8000/docs`, `/openapi.json`. Prueba de salud: `/health`.
