# Librería de organigrama

**Elegida: `graphview` 1.5.1** (layout `BuchheimWalkerAlgorithm`, orientación arriba-abajo).

**Por qué**
- Trae layout de árbol jerárquico listo (Buchheim-Walker) y dibuja las líneas de mando.
- Cada nodo es un widget normal de Flutter, así que se integra con el Design System y es tocable (abre la ficha MOF).
- Incluye zoom y desplazamiento (usa `InteractiveViewer` por dentro), sin código extra.
- Funciona en Web, escritorio y móvil con el mismo código.

**Descartada:** `org_chart` (más enfocada en arrastrar nodos, pero menos flexible para nuestros nodos personalizados).

**Mover nodos:** se hace con botones desde la ficha del nodo ("Mover" → elegir nuevo superior), validando que no se creen ciclos. Arrastrar y soltar directo queda como mejora futura.
