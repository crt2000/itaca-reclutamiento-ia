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

```bash
# Con datos de ejemplo (no necesita backend)
flutter run -d linux
# o en el navegador
flutter run -d chrome

# Con la API real de Dandy (backend corriendo en localhost:8000)
flutter run -d linux --dart-define=USE_MOCK=false --dart-define=API_BASE_URL=http://localhost:8000
# Simular otra empresa (prueba de aislamiento)
flutter run -d linux --dart-define=USE_MOCK=false --dart-define=TENANT_ID=22222222-2222-2222-2222-222222222222
```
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
- Integrar en el shell de navegación de Isabel: la entrada es `PuestosPage(repositorio: ...)`
  y el repositorio sale de `OrgChartModule.crearRepositorio(config)`.

## Datos de ejemplo

`assets/mock/org_mof_mock.json`: 2 unidades de negocio (Marketing y Conversemos) con 3 subáreas,
10 puestos (los mismos nombres del organigrama de Edu) y 6 procesos MAPRO.
**No son MOF reales de Ítaca.** Un puesto (Analista de Calidad) no tiene MOF a propósito, para ver ese estado.
