# HUB Ítaca · App Flutter (Root Crew Code)

| Parte | Responsable | Sección |
|---|---|---|
| Acceso multiempresa, menú por rol, panel Superadmin, usuarios, importación/exportación y auditoría (Sem. 3 y 5) | Isabel | [App completa](#app-completa-isabel--semanas-3-y-5) |
| Perfiles de puesto y ficha MOF (Sem. 4) | Dayana | [Perfiles de puesto](#org_chart--parte-1-semana-4-perfiles-de-puesto-y-ficha-mof) |
| Organigrama interactivo y validación del gerente (Sem. 5) | Edu | Su paquete [`../root_crew_org_chart`](../root_crew_org_chart/README.md), integrado en la opción "Organigrama" |

## App completa (Isabel · Semanas 3 y 5)

`main.dart` abre el **login**; después cada usuario ve **solo las secciones de su rol**. La pantalla de puestos de
Dayana quedó dentro del menú sin cambios.

### Ejecutar (Windows, PowerShell)

```powershell
cd frontend
oot_crew_mof
flutter pub get
flutter run -d chrome          # o: flutter run -d edge
```

Con datos de ejemplo no hace falta backend. En el login, abre **"Usuarios de prueba"** y toca uno para rellenar el
formulario. Contraseña de todos: `Itaca.Demo2026`.

| Rol | Correo | Empresa |
|---|---|---|
| Superadmin | `superadmin@itaca.test` (y `equipo@rootcrew.test`) | Ítaca · Plataforma |
| Admin de Empresa | `admin@grupoitaca.test` | Grupo Ítaca |
| Gerente de Unidad | `gerente@grupoitaca.test` | Grupo Ítaca |
| Analista GDH | `analista@grupoitaca.test` | Grupo Ítaca |
| Postulante | `postulante@grupoitaca.test` | Grupo Ítaca |
| Admin / Gerente / Analista | `admin@`, `gerente@`, `analista@andinaretail.test` | Andina Retail (2.ª empresa) |
| Usuario desactivado | `rosa.quispe@grupoitaca.test` | Grupo Ítaca (debe ser rechazado) |

**Demo de aislamiento:** entra como `admin@grupoitaca.test` y luego como `admin@andinaretail.test`: cada uno ve sus
propios usuarios, puestos e historial.

### Modos (`--dart-define`)

| Modo | Comando | Para qué |
|---|---|---|
| Todo de ejemplo (por defecto) | `flutter run -d chrome` | Demo sin backend |
| Login de ejemplo + datos reales de Dandy | `flutter run -d chrome --dart-define=USE_MOCK=false --dart-define=USE_MOCK_AUTH=true` | Probar puestos e importación con el backend real **mientras no esté el login de Diego** |
| Todo real | `flutter run -d chrome --dart-define=USE_MOCK=false` | Cuando exista la API de Diego |
| Sesión corta (probar "sesión vencida") | `flutter run -d chrome --dart-define=MOCK_TOKEN_SEGUNDOS=20 --dart-define=MOCK_SESION_SEGUNDOS=60` | A los 60 s vuelve al login con el aviso |

- `API_BASE_URL` (por defecto `http://localhost:8000`) apunta al backend. En modo mixto, cada empresa de ejemplo usa
  su `tenant_id` real (`1111…` Grupo Ítaca, `2222…` Andina Retail): siembra ambas con
  `python -m app.seed` y `python -m app.seed --tenant 22222222-2222-2222-2222-222222222222`.
- Seguridad: el token vive **solo en memoria** (no en el navegador); se renueva solo antes de vencer y, si el
  servidor responde 401, la app vuelve al login con el aviso "Tu sesión venció".

### Qué incluye

| Requisito del plan | Dónde está |
|---|---|
| Navegación responsive: menú lateral (escritorio/tablet) y barra inferior con "Más" (celular), por rol | `lib/features/shell/app_shell.dart` |
| Login con errores claros (credenciales, usuario desactivado, sin conexión, sesión vencida) y cierre de sesión | `lib/features/auth_tenant/presentation/pages/login_page.dart`, `sesion_controller.dart` |
| Panel Superadmin: empresas, crear empresa, asignar administrador, ver/registrar licencia | `lib/features/auth_tenant/presentation/pages/empresas_page.dart` |
| Usuarios y roles: crear, asignar uno de los roles, activar/desactivar | `lib/features/auth_tenant/presentation/pages/usuarios_page.dart` |
| Importación con plantilla, vista previa con errores por fila, confirmación todo o nada y exportación | `lib/features/org_import_export/` (API real de Dandy) |
| Historial de auditoría con filtros (usuario, entidad, acción, fechas) | `lib/features/audit/` |
| Organigrama de Edu con el **rol y nombre reales** del login (solo el Gerente valida), armado con las áreas y puestos de la empresa; validar y editar queda en el historial | `lib/features/organigrama/` (usa el paquete `root_crew_org_chart` por `path`, sin copiar código) |
| Matriz de permisos por rol (propuesta) | `lib/features/auth_tenant/domain/entities/rol.dart` |
| Contrato de API para Diego | [`docs/auth_tenant/CONTRATO_API_FRONT.md`](../../docs/auth_tenant/CONTRATO_API_FRONT.md) |
| Backend simulado (tokens, permisos 403, aislamiento 404) | `lib/mock_backend/` y `assets/mock/hub_mock.json` |

```
lib/
├── main.dart              arranca HubItacaApp (login + menú)
├── app/                   entorno (mock o API real) y app raíz
├── core/                  red (ApiCliente, errores), archivos, widgets comunes
├── mock_backend/          backend simulado para trabajar sin servidor
└── features/
    ├── auth_tenant/       login, sesión, empresas, usuarios, roles
    ├── shell/             menú por rol
    ├── org_chart/         perfiles de puesto (Dayana)
    ├── org_import_export/ importar y exportar (API de Dandy)
    └── audit/             historial de cambios
```

### Pruebas

```powershell
flutter analyze
flutter test
```
Cubren login, permisos por rol, aislamiento entre empresas, licencia, renovación y vencimiento de sesión,
importación con errores, auditoría (incluye que editar un puesto queda registrado con el usuario) y el
organigrama integrado (rol real, validación solo del gerente, árbol desde los puestos, historial).

### Pendiente

- Conectar el login real cuando Diego publique su API (contrato en `docs/auth_tenant/CONTRATO_API_FRONT.md`).
- Organigrama: guardar los cambios del constructor y la validación en el backend (hoy viven mientras la app esté
  abierta). Falta el endpoint de validación (Diego) y la edición de áreas en la API.
- Validar la matriz de permisos con los supervisores de Ítaca.
- En modo ejemplo, la vista previa de importación no lee el Excel: devuelve la respuesta real que dio el backend de
  Dandy para sus archivos de prueba. Con `USE_MOCK=false` se valida el archivo de verdad.

---

# org_chart · Parte 1 (Semana 4): Perfiles de puesto y ficha MOF

**Responsable:** Dayana (Frontend Flutter) · **Equipo:** Root Crew Code · **Reto 8 Ítaca HackTeam**

Pantallas para crear, editar, listar y consultar perfiles de puesto (MOF), con los datos del
contrato de Dandy (`S4_Dandy_API.json`, rama `feature/org-mof-dandy`).

## Qué incluye

| Requisito del plan | Dónde está |
|---|---|
| Formulario dinámico (nombre, área, reporta a, funciones, responsabilidades, competencias, requisitos mínimos/deseables, procesos MAPRO), con filas que se agregan y quitan | `presentation/pages/puesto_form_page.dart`, `widgets/campo_lista_dinamica.dart` |
| Listado por unidad de negocio, con búsqueda y filtro por área | `presentation/pages/puestos_page.dart` |
| Vista de detalle del puesto (ficha MOF con % de completitud) | `presentation/pages/puesto_detalle_page.dart`, `widgets/ficha_puesto_view.dart` |
| Funciones por unidad de negocio | `presentation/pages/funciones_unidad_page.dart` (botón ☰ de la barra superior) |
| Validaciones visibles (obligatorios, no reportarse a sí mismo, sin ciclos, máximos) | `domain/validators/puesto_validator.dart` |
| Responsive: escritorio (lista + ficha lado a lado, formulario en 2 columnas) y celular | `core/layout/breakpoints.dart` (600 / 1000 px) |
| Datos de ejemplo y capa de datos separada (cambiar a la API real con un parámetro) | `data/mock/org_mock_api.dart`, `assets/mock/org_mof_mock.json` |
| Arquitectura por features | `lib/features/org_chart/{domain,data,presentation}` |

```
lib/
├── main.dart
├── core/            config (USE_MOCK, API_BASE_URL, TENANT_ID), tema, breakpoints
└── features/org_chart/
    ├── domain/        entidades, repositorio (interfaz), validaciones, errores
    ├── data/          cliente Dio (API real), mock (misma API en memoria), mapeo JSON
    └── presentation/  páginas, controlador del listado, widgets
```

## Cómo ejecutarlo (Linux / Omarchy)

### 1. Instalar Flutter (una sola vez)

```bash
sudo pacman -S --needed git clang cmake ninja pkgconf gtk3 unzip xz
git clone https://github.com/flutter/flutter.git -b stable ~/flutter
echo 'export PATH="$HOME/flutter/bin:$PATH"' >> ~/.bashrc && source ~/.bashrc
flutter doctor
```
(Si ya tienes Flutter, salta este paso.) Para correrlo en el navegador de Omarchy (Chromium):
`echo 'export CHROME_EXECUTABLE=/usr/bin/chromium' >> ~/.bashrc`.

### 2. Preparar el proyecto

```bash
cd root_crew_mof
flutter create --project-name root_crew_mof --platforms=linux,web,android .
flutter pub get
flutter analyze
flutter test
```
`flutter create .` solo agrega las carpetas de plataforma que faltan (linux/, web/, android/);
no reemplaza el código de `lib/` ni de `test/`.

### 3. Ejecutar

Ahora la app abre primero el login (ver [App completa](#app-completa-isabel--semanas-3-y-5)); entra con
`analista@grupoitaca.test` / `Itaca.Demo2026` para llegar a esta pantalla.

```bash
# Con datos de ejemplo (no necesita backend)
flutter run -d linux
# o en el navegador
flutter run -d chrome

# Con la API real de Dandy (backend corriendo en localhost:8000) y login de ejemplo
flutter run -d linux --dart-define=USE_MOCK=false --dart-define=USE_MOCK_AUTH=true --dart-define=API_BASE_URL=http://localhost:8000
# Otra empresa (prueba de aislamiento): entra con admin@andinaretail.test (tenant 2222…)
```
La empresa ahora sale de la sesión iniciada; `TENANT_ID` ya no se usa en la app completa.
Notas:
- En un emulador Android, `localhost` del PC es `http://10.0.2.2:8000`.
- En el navegador (`-d chrome`) contra la API real, el backend necesita CORS habilitado; si falla, usa `-d linux`.
- Con datos de ejemplo, lo que crees o edites se pierde al cerrar la app (no hay base de datos).

## Contrato con la API (Dandy)

| Pantalla | Endpoint |
|---|---|
| Listado | `GET /api/v1/org/puestos?q=&area_id=&incluir_subareas=true&page=&size=` |
| Filtros de unidad/área | `GET /api/v1/org/areas` |
| Detalle | `GET /api/v1/org/puestos/{id}` (incluye `mof` y `procesos`) |
| Crear | `POST /api/v1/org/puestos` (con `mof` y `procesos` en el mismo cuerpo) |
| Editar | `PATCH /api/v1/org/puestos/{id}` (`reporta_a_puesto_id: null` quita el jefe) |
| Eliminar | `DELETE /api/v1/org/puestos/{id}` (409 si tiene subordinados) |
| Procesos MAPRO | `GET /api/v1/org/procesos` |

Los errores 404 / 409 / 422 del backend se muestran en pantalla con el mensaje `detail` de FastAPI.

## Pendiente

- Probar contra la API real con PostgreSQL (Dandy aún lo está probando).
- Login JWT (Diego): cuando esté, pasar el token con `--dart-define=API_TOKEN=...` o, mejor,
  conectar el interceptor de Dio de `core/network` del equipo.
- Ajustar campos del formulario según las respuestas de los supervisores (`S4_Dandy_MOF_pendientes.md`):
  nivel de competencias, requisitos por tipo, condiciones del puesto, etc.
- Reemplazar `core/theme/app_theme.dart` por el Design System de la Semana 2 si ya existe.
- ~~Integrar en el shell de navegación de Isabel~~ Hecho: `PuestosPage` está en la opción "Puestos" del menú.

## Datos de ejemplo

`assets/mock/org_mof_mock.json`: 2 unidades de negocio (Marketing y Conversemos) con 3 subáreas,
10 puestos (los mismos nombres del organigrama de Edu) y 6 procesos MAPRO.
**No son MOF reales de Ítaca.** Un puesto (Analista de Calidad) no tiene MOF a propósito, para ver ese estado.

## Semana 6 · Dayana (S6-A5 y S6-N3)

### S6-A5 · Perfiles de puesto contra la API real
- Los puestos usan el mismo cliente HTTP que login, usuarios y auditoría (`core/network/HttpCliente`), a través de
  `features/org_chart/data/api/org_api_desde_cliente.dart`: token de la sesión, renovación automática, cierre de
  sesión con 401 y errores en el formato `{"error": {"mensaje"}}`.
- Sin `X-Tenant-ID` con login real (la empresa sale del token). Solo se envía con `USE_MOCK_AUTH=true`.
- El Gerente de Unidad solo consulta: se ocultan "Nuevo puesto", "Editar" y "Eliminar"
  (`features/org_chart/presentation/permisos_puestos.dart`, permiso `org.write` de la matriz de Diego).

```bash
flutter run -d linux --dart-define=USE_MOCK=false --dart-define=USE_MOCK_AUTH=false \
  --dart-define=API_BASE_URL=http://localhost:8000
```

### S6-N3 · Solicitar personal (Gerente de Unidad)
- Menú del gerente → **Solicitudes**: sus solicitudes con estado (enviada, aprobada, observada con comentario de GDH)
  y el botón **Solicitar personal**.
- Pantalla: elige un puesto activo de su unidad, ve el perfil (MOF) en lectura y completa motivo, cantidad y fecha.
  Un puesto sin MOF no se puede solicitar.
- Para el atajo desde el organigrama (S6-N4, Edu): `SolicitarPersonalPage(puestos: ..., solicitudes: ..., puestoInicialId: id)`.
- Datos de ejemplo por defecto (`USE_MOCK_SOLICITUDES=true`) hasta que exista la API de Diego (S6-N1).
  Contrato propuesto: [`docs/recruitment/CONTRATO_SOLICITUD_PERSONAL.md`](../../docs/recruitment/CONTRATO_SOLICITUD_PERSONAL.md).

## Convocatorias (S7-5 · Isabel)

Bandeja de convocatorias: GDH ve, edita, envía a revisión, devuelve (con comentario) y publica; el gerente solo
consulta las de su unidad. Los textos son texto plano y se pueden copiar por canal (redes / bolsa de trabajo).

- Por defecto usa **datos de ejemplo** (`USE_MOCK_CONVOCATORIAS=true`).
- Con la API de Dandy (S6-N2) en `develop`: `--dart-define=USE_MOCK=false --dart-define=USE_MOCK_AUTH=false --dart-define=USE_MOCK_SOLICITUDES=false --dart-define=USE_MOCK_CONVOCATORIAS=false --dart-define=API_BASE_URL=http://127.0.0.1:8000`
- Pendiente: enlace público por canal con `?f=` (S7-1).

## Portal del postulante (S7-3 · Dayana)

Sin iniciar sesión: en el login, **"¿Buscas empleo? Mira las convocatorias y postula"**.

1. **Convocatorias abiertas** y su detalle (texto publicado por GDH).
2. **Postular en 4 pasos**, pensado para celular: tus datos → tu CV → preguntas del puesto → confirmar.
   Cada paso se valida al pulsar "Siguiente".
   - CV en PDF o Word (.docx), máximo 5 MB, revisando el **tipo real** del archivo (no solo la extensión).
   - Consentimiento obligatorio (Ley N.º 29733) y se guarda su versión.
3. **Confirmación con el código** de seguimiento (`POST-AAAA-NNNN`). El botón "Seguir mi postulación"
   abre el seguimiento de Edu (S7-4) con ese código.

Enlace directo para redes (S7-1): `/?convocatoria=<id>&f=linkedin` abre la convocatoria lista para postular.

Datos de ejemplo por defecto (`USE_MOCK_POSTULACION=true`) hasta que exista la API pública S7-2.
Contrato propuesto para Diego: [`docs/postulacion/CONTRATO_API_POSTULACION.md`](../../docs/postulacion/CONTRATO_API_POSTULACION.md).

## Detalle del candidato (S8-4 · Dayana)

Solo **Analista GDH**: Convocatorias → una **publicada** → **Ver postulantes** → un candidato.

- **Puntaje 0–100** y su **desglose por requisito**: los mínimos marcan "cumple / no cumple" y los
  deseables suman según su peso; cada uno con su explicación y la evidencia del CV.
- **Alertas**: texto oculto en el CV que se ignoró y mínimos no cumplidos. La IA no descarta a nadie:
  la decisión "pasa / no pasa" es de GDH (bandeja S8-3, Isabel).
- **CV** convertido a datos (experiencia, formación, conocimientos) y botón para descargar el archivo original.
- **Respuestas** a las preguntas del puesto y **datos de contacto**.

La lista "Postulantes" es mínima (solo para llegar al detalle): la bandeja completa con filtros y
decisión es S8-3 y puede abrir `CandidatoDetallePage(repositorio: ..., candidatoId: ..., archivos: ...)`.

Datos de ejemplo por defecto (`USE_MOCK_CANDIDATOS=true`). Contrato propuesto:
[`docs/candidatos/CONTRATO_API_CANDIDATOS.md`](../../docs/candidatos/CONTRATO_API_CANDIDATOS.md).

## Informe por candidato (S9-4 · Dayana)

Para preparar la entrevista. GDH lo abre desde el detalle del candidato con **Ver informe**. El panel
del gerente (S9-3, Isabel) puede abrir `InformeCandidatoPage(repositorio: ..., candidatoId: ..., archivos: ...)`.

- **Nivel de correspondencia** (alta / media / baja) con el puntaje y el resumen. Si no cumple un
  mínimo, la correspondencia es baja aunque sume puntos.
- **Cumplimiento del perfil**: cada requisito con su resultado y sus puntos.
- **Fortalezas**, con la evidencia del CV.
- **Aspectos a explorar en la entrevista**, cada uno con una pregunta sugerida (se puede copiar).
- Botón **Descargar PDF** (A4). En escritorio va en el encabezado y en celular, fijo abajo.

El informe se arma con datos ya calculados (sin volver a llamar a la IA). En modo de ejemplo
(`USE_MOCK_INFORMES=true`, por defecto) la app lo arma con `ArmadorInforme` y genera el PDF con el
paquete `pdf`. Con el backend, ambos vienen de S9-1. Contrato propuesto:
[`docs/informes/CONTRATO_API_INFORMES.md`](../../docs/informes/CONTRATO_API_INFORMES.md).
