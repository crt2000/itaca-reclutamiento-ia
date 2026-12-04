# Campos del MOF por confirmar con los supervisores de Ítaca

**Módulo:** org_mof · **Responsable:** Dandy · **Semana 4**

La ficha MOF implementada hoy tiene: `mision`, `funciones_principales`, `responsabilidades`, `competencias_blandas`, `requisitos_minimos`, `requisitos_deseables` (todas listas de texto, salvo la misión) y la vinculación con procesos MAPRO (rol `responsable` o `participa`). Los MOF del seed son **datos de ejemplo**; necesitamos los MOF reales de al menos 2 unidades de negocio.

## Preguntas

1. **Competencias blandas con nivel:** ¿basta con el nombre ("Liderazgo") o se necesita un nivel esperado (básico / intermedio / avanzado) para que la IA evalúe contra él?
2. **Requisitos separados por tipo:** ¿se separan formación académica, experiencia (años), conocimientos técnicos, idiomas y certificaciones? Hoy son texto libre en "mínimos" y "deseables".
3. **Peso de cada requisito** para la evaluación asistida por IA (Fase 5): ¿lo define el MOF o el requerimiento?
4. **Relaciones del puesto:** ¿se registran coordinaciones internas/externas además de "reporta a"? ¿Puestos que supervisa?
5. **Condiciones del puesto:** ¿modalidad (presencial/remoto/híbrido), jornada, ubicación y rango salarial van en el MOF, en la plaza o en el requerimiento? (decisión 3 de la sección 22 de la propuesta).
6. **Aprobación del MOF:** ¿quién aprueba un MOF nuevo o modificado (GTH, Gerencia)? Hoy solo se guarda un contador `version`; el historial completo lo cubre la auditoría (Diego, Sem. 5).
7. **Código del puesto:** ¿Ítaca ya usa códigos (ej. MKT-001)? Si no, el sistema los genera (P0001).
8. **Plazas:** la propuesta separa puesto, plaza y persona. Este módulo cubre **puestos**; ¿las plazas (vacante/ocupada) entran en la Fase 2 o en la etapa de requerimientos?
9. **MAPRO:** ¿basta con código, nombre y descripción del proceso, o se necesitan actividades, entradas y salidas?

## Insumos que necesitamos de Ítaca
- MOF reales de al menos 2 unidades de negocio (Sem. 4).
- Archivos Excel/CSV de los organigramas actuales (Sem. 5), para ajustar la plantilla de importación a su formato.
