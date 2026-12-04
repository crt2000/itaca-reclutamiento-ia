# Errores puestos a propósito en S5_Dandy_Prueba_con_errores.xlsx

El archivo tiene 34 filas de datos; 9 tienen un error.

| Fila Excel | Columna | Error |
|---|---|---|
| 9 | codigo_puesto | Código repetido (ya usado en la fila 8) |
| 10 | puesto | Campo obligatorio |
| 12 | reporta_a | Un puesto no puede reportarse a sí mismo |
| 14 | reporta_a | El puesto 'COM-999' no existe ni está en el archivo |
| 19 | estado | Valor inválido. Use: activo o inactivo |
| 21 | area_padre | El área padre no existe ni aparece como 'area' en el archivo |
| 23 | funciones_principales | Obligatorio cuando se llenan datos del MOF |
| 29 | procesos_mapro | El proceso 'MAP-XXX-99' no existe |
| 31 | tipo_area | Valor inválido. Use: unidad_negocio, gerencia, departamento, area, equipo |

`S5_Dandy_Prueba_valida.xlsx` es el mismo archivo corregido: se importa sin errores.
