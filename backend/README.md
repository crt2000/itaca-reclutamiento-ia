# Backend · HUB Ítaca

FastAPI + SQLAlchemy 2 + Alembic + PostgreSQL + Redis. Monolito modular.

## S6-A2 · Arranque local (Windows, Python 3.12)

Requisitos: Git, uv (o Python 3.12), Docker Desktop con WSL 2 y acceso al repositorio. Iniciar Docker Desktop. Trabajar únicamente con una base local de desarrollo. Desde PowerShell, si es una instalación nueva:

```powershell
git clone -b develop https://github.com/crt2000/itaca-reclutamiento-ia.git
cd itaca-reclutamiento-ia/backend
uv venv --python 3.12 .venv
uv pip install --python .\.venv\Scripts\python.exe -r requirements-dev.txt
.\.venv\Scripts\python.exe scripts/preparar_entorno_auth.py
```

Si ya tienes el repositorio, actualizar tu rama de trabajo siguiendo el flujo Git del equipo y entrar en `backend`. Si ya existe `.venv`, reutilizarlo e instalar las dependencias actualizadas. Alternativa sin uv: `py -3.12 -m venv .venv` y `.\.venv\Scripts\python.exe -m pip install -r requirements-dev.txt`. El script crea `.env` si no existe, genera `JWT_SECRET` aleatorio y habilita `DEMO_MODE=true` **solo para desarrollo local**. Conserva una clave válida y no imprime secretos. No lo ejecutes contra una instalación real. Si ya tienes datos, respalda la base antes de migrar.

Si PostgreSQL nativo ocupa 5432, para una instalación nueva usar `scripts/preparar_entorno_auth.py --postgres-port 5433` en lugar del último comando anterior. En una instalación existente, comprueba manualmente que `POSTGRES_PORT` y `DATABASE_URL` coincidan; no cambies la base sin verificar los datos. Redis usa 6380 por defecto; `--redis-port` permite otro puerto en una instalación nueva. No sobrescribir `.env` existente ni borrar volúmenes. El script rechaza conexiones no previstas para el Docker local.

### Los cuatro comandos de arranque

Desde `backend`, con Docker Desktop iniciado y la configuración anterior completada:

```powershell
docker compose up -d postgres redis
.\.venv\Scripts\python.exe -m alembic upgrade heads
.\.venv\Scripts\python.exe -m app.modules.auth_tenant.bootstrap --demo
.\.venv\Scripts\python.exe -m uvicorn app.main:app --reload
```

**Antes de ejecutar el segundo comando**, esperar a que PostgreSQL acepte conexiones: `docker compose exec -T postgres pg_isready -U itaca -d itaca`. Redis: `docker compose exec -T redis redis-cli ping` debe responder `PONG`. `docker compose ps` muestra los servicios. Si algo falla, no continuar con el paso siguiente.

En Git Bash, desde `backend`, los mismos cuatro comandos son:

```bash
source .venv/Scripts/activate
docker compose up -d postgres redis
python -m alembic upgrade heads
python -m app.modules.auth_tenant.bootstrap --demo
python -m uvicorn app.main:app --reload
```

La activación es preparación de la terminal; no es un paso adicional del servidor. Mantener Uvicorn abierto durante las pruebas. El bootstrap conserva los datos existentes; no utilizar `--reset` en bases con información real.

### Usuarios de prueba

| Correo | Rol | Empresa |
|---|---|---|
| `superadmin@itaca.test` | Superadmin | Plataforma Ítaca |
| `equipo@itaca.test` | Superadmin (compatibilidad) | Plataforma Ítaca |
| `equipo@rootcrew.test` | Superadmin | Plataforma Ítaca |
| `admin@grupoitaca.test` | Admin empresa | Grupo Ítaca |
| `admin@andinaretail.test` | Admin empresa | Andina Retail |
| `gerente@grupoitaca.test` | Gerente unidad | Grupo Ítaca |
| `gdh@grupoitaca.test` | Analista GDH (compatibilidad) | Grupo Ítaca |
| `analista@grupoitaca.test` | Analista GDH | Grupo Ítaca |
| `rosa.quispe@grupoitaca.test` | Analista GDH (inactiva al crear; prueba 403) | Grupo Ítaca |
| `gerente@andinaretail.test` | Gerente unidad | Andina Retail |
| `analista@andinaretail.test` | Analista GDH | Andina Retail |
| `postulante@grupoitaca.test` | Postulante | Grupo Ítaca |

Consultar las contraseñas **localmente** con `notepad .local_demo_credentials.json` desde `backend`. Cada instalación genera sus propias contraseñas aleatorias. No compartir el archivo. Conservarlo: si se pierde mientras las cuentas existen, bootstrap no restablece sus contraseñas. La empresa A tiene organigrama/MOF de ejemplo y B tiene una unidad y un puesto demo propio para pruebas de aislamiento. Si ya existe el seed se conserva. Los gerentes nuevos se asignan a la primera unidad raíz activa de su empresa; no se modifican cuentas existentes. Los diez correos del mock de Flutter están cubiertos y se conservan los dos correos anteriores por compatibilidad.

### Comprobación e integración Flutter

- Salud: http://127.0.0.1:8000/health; Swagger: http://127.0.0.1:8000/docs; OpenAPI: http://127.0.0.1:8000/openapi.json.
- En Swagger, `POST /api/v1/auth/login`, cuerpo `{"email":"admin@grupoitaca.test","password":"CONTRASEÑA_LOCAL"}`. Copiar solo `access_token` en **Authorize** (sin prefijo Bearer). `GET /api/v1/auth/me`, `GET /api/v1/org/puestos` deben devolver 200. Con el admin B, la lista es independiente. La cabecera HTTP es `Authorization: Bearer <access_token>`; no usar `X-Tenant-ID`.
- Desde `frontend/root_crew_mof`, con el código de integración de Isabel/Dayana/Edu disponible: `flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=USE_MOCK_AUTH=false --dart-define=API_BASE_URL=http://127.0.0.1:8000`. Para la nueva pantalla de Dayana, usar además `--dart-define=USE_MOCK_SOLICITUDES=false` cuando el contrato de requerimientos esté integrado. La URL base **no incluye `/api/v1`** porque el cliente Flutter ya lo añade a las rutas.
- CORS: en `DEMO_MODE=true`, acepta orígenes HTTP/HTTPS de `localhost`, `127.0.0.1` y `[::1]` en cualquier puerto (Flutter web); no autoriza hosts externos. En producción `DEMO_MODE=false`, definir `CORS_ORIGINS` como lista JSON de orígenes exactos, por ejemplo `["https://app.example.test"]`. No usar `*`. CORS no sustituye JWT ni RBAC. Para Android, `10.0.2.2` es la dirección del host del emulador estándar; puede requerir binding de Uvicorn y reglas de firewall adecuadas. El arranque documentado usa loopback para Flutter web/escritorio local.

### Pruebas y cierre

Desde otra terminal en `backend`: `.\.venv\Scripts\python.exe -m pytest -v`. Con Uvicorn activo: `.\.venv\Scripts\python.exe -X utf8 scripts/demo_entregables.py` (solo base demo, realiza modificaciones). Para cerrar: Ctrl+C en Uvicorn y `docker compose stop`. No ejecutar `docker compose down -v` (elimina volúmenes administrados por Compose).

## Integración y seguridad

- Bearer JWT y sesión revocable; `X-Tenant-ID` no determina empresa. Filtros de repositorio, defensa ORM y FKs compuestas. Catálogos globales y operación de Superadmin son excepciones explícitas.
- `docs/auth_tenant/IMPLEMENTACION.md`: contrato complementario, supuestos, permisos, activación, migraciones y límites. `entregas/S3_Diego_*`, `entregas/S5_Diego_*`: entregables históricos. No sobrescribirlos sin coordinación.
- La matriz es propuesta para GDH. Validación por unidad asignada. Para cuentas iniciales reales, secretos/SMTP y `python -m app.modules.auth_tenant.bootstrap --production` con `DEMO_MODE=false`.
- No publicar `.env`, claves JWT, tokens, credenciales ni datos reales. Las credenciales PostgreSQL del Docker local son exclusivamente para desarrollo.
- S6-A2 se considera cerrado cuando **otra persona** del equipo ejecuta este README y confirma login, CORS y consulta real. Guardar evidencia sin tokens ni contraseñas.

## S6-N1 · Solicitud de personal

`app/modules/recruitment` expone `/api/v1/requerimientos`. Contrato con ejemplos: [`docs/recruitment/CONTRATO_API_REQUERIMIENTOS.md`](../docs/recruitment/CONTRATO_API_REQUERIMIENTOS.md). Migración `recruitment_0001` agrega tabla, permisos e integridad multiempresa. El gerente solicita de su propia unidad con organigrama validado y MOF activo; GDH observa o aprueba. Primero validar la unidad con la API de organigrama, luego crear borrador y enviarlo. ID de solicitud UUID (string para Flutter); ID de puesto entero. Para demostrar el flujo HTTP y generar OpenAPI/evidencia **sin credenciales**, con el servidor iniciado y solo datos demo:

```powershell
.\.venv\Scripts\python.exe -X utf8 scripts/demo_semana6.py
```

Guarda `.local_evidencias/S6_Diego_evidencia.json` y `S6_Diego_OpenAPI_real.json` (privados/no versionados); crea una solicitud demo aprobada y su auditoría. No modifica el MOF ni borra datos. Para repetir el aislamiento Redis ejecutar además `scripts/demo_entregables.py` **antes** de esta demo: el script histórico modifica/restaura un puesto y devuelve la unidad a borrador. No ejecutar los scripts demo sobre datos reales.

## S6-N2 · Convocatoria generada del perfil

`app/modules/convocatorias` expone `/api/v1/convocatorias`. Contrato: [`docs/convocatorias/CONTRATO_API_CONVOCATORIAS.md`](../docs/convocatorias/CONTRATO_API_CONVOCATORIAS.md). Migración `convocatorias_0001` (después de `recruitment_0001`). GDH genera la convocatoria de una solicitud **aprobada**: texto para redes y texto para bolsa de trabajo, a partir del `perfil_snapshot`. Estados: borrador → en_revision → publicada; GDH puede editar, regenerar, devolver con comentario y publicar. El gerente solo consulta las de su unidad. El generador es intercambiable (`generador.py`); hoy usa plantillas, sin servicios externos.

Para regenerar los ejemplos y el OpenAPI (base en memoria, no toca la base local):

```powershell
.\.venv\Scripts\python.exe -X utf8 scripts/generar_convocatorias_s6.py
```

Escribe `entregas/S6_Dandy_Convocatorias_ejemplo.json` y `entregas/S6_Dandy_API.json`.

## S7-1 · Publicar convocatoria

`/convocatorias/{id}/enlaces` (enlace por canal con `?f=`), `/pieza` (PNG con logo y color de la empresa) y `/cerrar`. Migración `convocatorias_0002`; nueva dependencia `pillow` y variable `APP_PUBLIC_URL` (obligatoria con `DEMO_MODE=false`). Contrato: sección «Publicación (S7-1)» de [`CONTRATO_API_CONVOCATORIAS.md`](../docs/convocatorias/CONTRATO_API_CONVOCATORIAS.md). Ejemplos:

```powershell
.\.venv\Scripts\python.exe -X utf8 scripts/generar_publicacion_s7.py
```
