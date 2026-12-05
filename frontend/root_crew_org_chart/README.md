# Organigrama interactivo · Root Crew Code (Edu · Semana 5)

Módulo `org_chart` parte 2: visualizador, constructor y flujo de validación del gerente. Hoy usa datos mock.

## Ejecutar
```
flutter pub get
flutter run -d chrome      # web
flutter test               # pruebas del controlador
```

## Estructura (por features)
```
lib/features/org_chart/
  domain/        modelos (OrgNodo, Organigrama, roles, estados)
  data/          OrgRepository (interfaz) + MockOrgRepository + mock/organigrama_mock.json
  presentation/  OrgChartController (estado) + OrgChartPage (UI)
```

## Qué incluye
- Árbol vertical con zoom y desplazamiento (escritorio/tablet, ancho >= 700 px); lista jerárquica con scroll en móvil.
- Tocar un nodo abre su ficha (MOF provisional) y, si el rol puede editar: agregar dependiente, renombrar, mover (sin ciclos) y eliminar (con subárbol).
- Validación: botón "Validar organigrama" con confirmación, estado BORRADOR/VALIDADO, quién y cuándo. Solo el rol Gerente de Unidad puede validar. Cualquier cambio posterior vuelve a borrador.
- 18 nodos de ejemplo. Selector de rol simulado en la barra superior.

## Pendiente para integrar
- Reemplazar `MockOrgRepository` por `ApiOrgRepository` (API de Dandy para áreas/puestos; endpoint de validación de Diego). Cambia una línea en `main.dart`.
- Rol y usuario reales desde el login (Isabel/Diego); hoy son simulados.
- Ficha MOF real al tocar un puesto (Dandy + Dayana).
- Arrastrar y soltar directo en el árbol (hoy se mueve con botones).
