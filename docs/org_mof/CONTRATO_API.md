# Contrato de la API · módulo `org_mof` (puestos, MOF, MAPRO, importación)

**Responsable:** Dandy · **Semanas 4 y 5** · Base: `http://localhost:8000` · Prefijo: `/api/v1/org`
Documentación interactiva con el servidor corriendo: `http://localhost:8000/docs` · Especificación: `entregas/S4_Dandy_API.json`

Todos los ejemplos de este documento son **respuestas reales** del backend (generadas por `backend/scripts/generar_entregables.py`).

## Reglas generales

- **Empresa (tenant):** mientras no esté el login de Diego, el backend usa un tenant de prueba fijo (`11111111-1111-1111-1111-111111111111`, con datos del seed). En desarrollo se puede enviar el header `X-Tenant-ID: <uuid>` para simular otra empresa. Cuando llegue el JWT, el tenant saldrá del token y el frontend solo enviará `Authorization: Bearer ...`.
- **Listados paginados** devuelven `{ "items": [...], "total": 27, "page": 1, "size": 20, "pages": 2 }`.
- **Errores** siempre con el mismo formato: `{ "error": { "codigo", "mensaje", "detalles": [{ "campo", "motivo" }] } }`. Códigos: `validacion` (422), `regla_de_negocio` (422), `conflicto` (409), `no_encontrado` (404).
- **Fechas** en ISO 8601 UTC. **IDs** enteros. **Ediciones** con `PATCH` (solo los campos que cambian).

## Mapa de pantallas → endpoints

| Pantalla | Quién | Endpoints |
|---|---|---|
| Formulario crear/editar puesto | Dayana | `GET /areas` (combo área), `GET /puestos?q=` (combo "reporta a"), `GET /procesos` (MAPRO), `POST /puestos`, `PATCH /puestos/{id}` |
| Listado de puestos por unidad | Dayana | `GET /areas?solo_raiz=true` (unidades), `GET /puestos?area_id=&incluir_subareas=true&q=` |
| Detalle del puesto | Dayana | `GET /puestos/{id}` |
| Importación / exportación | Isabel | `GET /importacion/plantilla?formato=xlsx\|csv\|docx`, `POST /importacion/vista-previa` (Excel, CSV o Word), `POST /importacion/{lote_id}/confirmar`, `GET /exportacion?formato=xlsx\|csv` |
| Organigrama interactivo | Edu | `GET /organigrama`, y para editar: `POST/PATCH/DELETE /areas` y `/puestos` |


## 1. Áreas (unidades de negocio, áreas, equipos)

### Listar áreas

`GET /api/v1/org/areas?solo_raiz=true` → **200**

Filtros: `q` (texto), `tipo`, `area_padre_id` (hijas directas), `solo_raiz=true` (unidades de negocio), `page`, `size`.

Response:

```json
{
  "items": [
    {
      "id": 4,
      "nombre": "Conversemos",
      "codigo": null,
      "tipo": "unidad_negocio",
      "descripcion": null,
      "area_padre_id": null,
      "activo": true,
      "created_at": "2026-12-04T01:51:42.468187",
      "updated_at": "2026-12-04T01:51:42.468187"
    },
    {
      "id": 1,
      "nombre": "Marketing",
      "codigo": null,
      "tipo": "unidad_negocio",
      "descripcion": null,
      "area_padre_id": null,
      "activo": true,
      "created_at": "2026-12-04T01:51:42.463099",
      "updated_at": "2026-12-04T01:51:42.463099"
    }
  ],
  "total": 2,
  "page": 1,
  "size": 20,
  "pages": 1
}
```

### Crear área (unidad de negocio)

`POST /api/v1/org/areas` → **201**

`tipo`: `unidad_negocio` · `gerencia` · `departamento` · `area` (por defecto) · `equipo`.

Request:

```json
{
  "nombre": "Recursos Humanos",
  "tipo": "unidad_negocio",
  "codigo": "RRHH"
}
```

Response:

```json
{
  "id": 7,
  "nombre": "Recursos Humanos",
  "codigo": "RRHH",
  "tipo": "unidad_negocio",
  "descripcion": null,
  "area_padre_id": null,
  "activo": true,
  "created_at": "2026-12-04T01:51:42.701617Z",
  "updated_at": "2026-12-04T01:51:42.701617Z"
}
```

### Crear subárea

`POST /api/v1/org/areas` → **201**

`area_padre_id` debe existir en la misma empresa.

Request:

```json
{
  "nombre": "Selección",
  "area_padre_id": 7
}
```

Response:

```json
{
  "id": 8,
  "nombre": "Selección",
  "codigo": null,
  "tipo": "area",
  "descripcion": null,
  "area_padre_id": 7,
  "activo": true,
  "created_at": "2026-12-04T01:51:42.720975Z",
  "updated_at": "2026-12-04T01:51:42.720975Z"
}
```

### Editar área (PATCH parcial: solo se envían los campos que cambian)

`PATCH /api/v1/org/areas/{id}` → **200**

Request:

```json
{
  "descripcion": "Gestión del talento humano"
}
```

Response:

```json
{
  "id": 7,
  "nombre": "Recursos Humanos",
  "codigo": "RRHH",
  "tipo": "unidad_negocio",
  "descripcion": "Gestión del talento humano",
  "area_padre_id": null,
  "activo": true,
  "created_at": "2026-12-04T01:51:42.701617",
  "updated_at": "2026-12-04T01:51:42.738181Z"
}
```

### Eliminar área

`DELETE /api/v1/org/areas/{id}` → **409**

`DELETE /api/v1/org/areas/{id}` → **204** si está vacía. Si tiene subáreas o puestos:

Response:

```json
{
  "error": {
    "codigo": "conflicto",
    "mensaje": "No se puede eliminar: el área tiene 2 subárea(s)",
    "detalles": []
  }
}
```

## 2. Puestos y ficha MOF

### Crear puesto con su ficha MOF y procesos

`POST /api/v1/org/puestos` → **201**

`codigo` es opcional (si no se envía se genera `P0001`, `P0002`...). `mof` y `procesos` son opcionales.

Request:

```json
{
  "nombre": "Jefe de Selección",
  "codigo": "GTH-001",
  "area_id": 7,
  "estado": "activo",
  "mof": {
    "mision": "Liderar los procesos de reclutamiento y selección.",
    "funciones_principales": [
      "Revisar requerimientos de personal",
      "Conformar la terna de candidatos"
    ],
    "responsabilidades": [
      "Plazos de cobertura de plazas"
    ],
    "competencias_blandas": [
      "Liderazgo",
      "Comunicación efectiva"
    ],
    "requisitos_minimos": [
      "Titulado en Psicología",
      "3 años en selección de personal"
    ],
    "requisitos_deseables": [
      "Diplomado en Gestión del Talento"
    ]
  },
  "procesos": [
    {
      "proceso_id": 7,
      "rol": "responsable"
    }
  ]
}
```

Response:

```json
{
  "id": 11,
  "codigo": "GTH-001",
  "nombre": "Jefe de Selección",
  "area_id": 7,
  "area_nombre": "Recursos Humanos",
  "reporta_a_puesto_id": null,
  "reporta_a_nombre": null,
  "estado": "activo",
  "tiene_mof": true,
  "created_at": "2026-12-04T01:51:42.793262Z",
  "updated_at": "2026-12-04T01:51:42.793262Z",
  "mof": {
    "mision": "Liderar los procesos de reclutamiento y selección.",
    "funciones_principales": [
      "Revisar requerimientos de personal",
      "Conformar la terna de candidatos"
    ],
    "responsabilidades": [
      "Plazos de cobertura de plazas"
    ],
    "competencias_blandas": [
      "Liderazgo",
      "Comunicación efectiva"
    ],
    "requisitos_minimos": [
      "Titulado en Psicología",
      "3 años en selección de personal"
    ],
    "requisitos_deseables": [
      "Diplomado en Gestión del Talento"
    ],
    "version": 1,
    "updated_at": "2026-12-04T01:51:42.794786"
  },
  "procesos": [
    {
      "proceso_id": 7,
      "codigo": "MAP-GTH-01",
      "nombre": "Reclutamiento y selección",
      "rol": "responsable"
    }
  ]
}
```

### Crear puesto mínimo (solo obligatorios: `nombre`, `area_id`)

`POST /api/v1/org/puestos` → **201**

Request:

```json
{
  "nombre": "Analista de Selección",
  "area_id": 8,
  "reporta_a_puesto_id": 11
}
```

Response:

```json
{
  "id": 12,
  "codigo": "P0012",
  "nombre": "Analista de Selección",
  "area_id": 8,
  "area_nombre": "Selección",
  "reporta_a_puesto_id": 11,
  "reporta_a_nombre": "Jefe de Selección",
  "estado": "activo",
  "tiene_mof": false,
  "created_at": "2026-12-04T01:51:42.813734Z",
  "updated_at": "2026-12-04T01:51:42.816281Z",
  "mof": null,
  "procesos": []
}
```

### Listar puestos

`GET /api/v1/org/puestos?area_id=1&incluir_subareas=true&size=2` → **200**

Filtros: `q` (nombre o código), `area_id`, `incluir_subareas=true` (todos los puestos de una unidad de negocio), `estado`, `reporta_a_puesto_id`, `page`, `size` (máx. 100).

Response:

```json
{
  "items": [
    {
      "id": 6,
      "codigo": "MKT-006",
      "nombre": "Community Manager",
      "area_id": 3,
      "area_nombre": "Marketing Digital",
      "reporta_a_puesto_id": 5,
      "reporta_a_nombre": "Especialista en Marketing Digital",
      "estado": "activo",
      "tiene_mof": true,
      "created_at": "2026-12-04T01:51:42.540483",
      "updated_at": "2026-12-04T01:51:42.540483"
    },
    {
      "id": 2,
      "codigo": "MKT-002",
      "nombre": "Coordinador de Diseño y Contenido",
      "area_id": 2,
      "area_nombre": "Diseño y Contenido",
      "reporta_a_puesto_id": 1,
      "reporta_a_nombre": "Gerente de Marketing",
      "estado": "activo",
      "tiene_mof": true,
      "created_at": "2026-12-04T01:51:42.492090",
      "updated_at": "2026-12-04T01:51:42.492090"
    }
  ],
  "total": 6,
  "page": 1,
  "size": 2,
  "pages": 3
}
```

### Detalle de un puesto (incluye MOF y procesos)

`GET /api/v1/org/puestos/{id}` → **200**

Response:

```json
{
  "id": 11,
  "codigo": "GTH-001",
  "nombre": "Jefe de Selección",
  "area_id": 7,
  "area_nombre": "Recursos Humanos",
  "reporta_a_puesto_id": null,
  "reporta_a_nombre": null,
  "estado": "activo",
  "tiene_mof": true,
  "created_at": "2026-12-04T01:51:42.793262",
  "updated_at": "2026-12-04T01:51:42.793262",
  "mof": {
    "mision": "Liderar los procesos de reclutamiento y selección.",
    "funciones_principales": [
      "Revisar requerimientos de personal",
      "Conformar la terna de candidatos"
    ],
    "responsabilidades": [
      "Plazos de cobertura de plazas"
    ],
    "competencias_blandas": [
      "Liderazgo",
      "Comunicación efectiva"
    ],
    "requisitos_minimos": [
      "Titulado en Psicología",
      "3 años en selección de personal"
    ],
    "requisitos_deseables": [
      "Diplomado en Gestión del Talento"
    ],
    "version": 1,
    "updated_at": "2026-12-04T01:51:42.794786"
  },
  "procesos": [
    {
      "proceso_id": 7,
      "codigo": "MAP-GTH-01",
      "nombre": "Reclutamiento y selección",
      "rol": "responsable"
    }
  ]
}
```

### Editar puesto (PATCH parcial)

`PATCH /api/v1/org/puestos/{id}` → **200**

Para quitar el jefe: `"reporta_a_puesto_id": null`. Si se envía `mof` o `procesos`, se reemplazan.

Request:

```json
{
  "nombre": "Analista Senior de Selección",
  "estado": "activo"
}
```

Response:

```json
{
  "id": 12,
  "codigo": "P0012",
  "nombre": "Analista Senior de Selección",
  "area_id": 8,
  "area_nombre": "Selección",
  "reporta_a_puesto_id": 11,
  "reporta_a_nombre": "Jefe de Selección",
  "estado": "activo",
  "tiene_mof": false,
  "created_at": "2026-12-04T01:51:42.813734",
  "updated_at": "2026-12-04T01:51:42.881323Z",
  "mof": null,
  "procesos": []
}
```

### Crear o reemplazar la ficha MOF

`PUT /api/v1/org/puestos/{id}/mof` → **200**

Reemplaza la ficha completa y sube `version`. `funciones_principales` es obligatorio (mínimo 1). Las listas se limpian: se quitan vacíos y repetidos.

Request:

```json
{
  "funciones_principales": [
    "Publicar convocatorias",
    "Revisar CV"
  ],
  "competencias_blandas": [
    "Organización"
  ],
  "requisitos_minimos": [
    "Bachiller en Psicología"
  ]
}
```

Response:

```json
{
  "mision": null,
  "funciones_principales": [
    "Publicar convocatorias",
    "Revisar CV"
  ],
  "responsabilidades": [],
  "competencias_blandas": [
    "Organización"
  ],
  "requisitos_minimos": [
    "Bachiller en Psicología"
  ],
  "requisitos_deseables": [],
  "version": 1,
  "updated_at": "2026-12-04T01:51:42.899537Z"
}
```

### Obtener la ficha MOF

`GET /api/v1/org/puestos/{id}/mof` → **200**

**404** si el puesto aún no tiene ficha.

Response:

```json
{
  "mision": null,
  "funciones_principales": [
    "Publicar convocatorias",
    "Revisar CV"
  ],
  "responsabilidades": [],
  "competencias_blandas": [
    "Organización"
  ],
  "requisitos_minimos": [
    "Bachiller en Psicología"
  ],
  "requisitos_deseables": [],
  "version": 1,
  "updated_at": "2026-12-04T01:51:42.899537"
}
```

### Reemplazar procesos MAPRO del puesto

`PUT /api/v1/org/puestos/{id}/procesos` → **200**

`rol`: `responsable` o `participa` (por defecto). `GET` en la misma ruta devuelve la lista.

Request:

```json
[
  {
    "proceso_id": 7,
    "rol": "participa"
  }
]
```

Response:

```json
[
  {
    "proceso_id": 7,
    "codigo": "MAP-GTH-01",
    "nombre": "Reclutamiento y selección",
    "rol": "participa"
  }
]
```

## 3. Procesos MAPRO

### Crear proceso

`POST /api/v1/org/procesos` → **201**

También: `GET/PATCH/DELETE /api/v1/org/procesos/{id}`. No se puede borrar un proceso vinculado a puestos (409).

Request:

```json
{
  "codigo": "MAP-GTH-01",
  "nombre": "Reclutamiento y selección",
  "descripcion": "Desde el requerimiento hasta la contratación"
}
```

Response:

```json
{
  "id": 7,
  "codigo": "MAP-GTH-01",
  "nombre": "Reclutamiento y selección",
  "descripcion": "Desde el requerimiento hasta la contratación",
  "created_at": "2026-12-04T01:51:42.764899Z",
  "updated_at": "2026-12-04T01:51:42.764899Z"
}
```

### Listar procesos

`GET /api/v1/org/procesos?size=2` → **200**

Filtro `q`.

Response:

```json
{
  "items": [
    {
      "id": 4,
      "codigo": "MAP-CON-01",
      "nombre": "Atención de consultas",
      "descripcion": "Recepción y respuesta de consultas de usuarios.",
      "created_at": "2026-12-04T01:51:42.459753",
      "updated_at": "2026-12-04T01:51:42.459753"
    },
    {
      "id": 5,
      "codigo": "MAP-CON-02",
      "nombre": "Seguimiento de casos",
      "descripcion": "Registro y cierre de casos derivados.",
      "created_at": "2026-12-04T01:51:42.459753",
      "updated_at": "2026-12-04T01:51:42.459753"
    }
  ],
  "total": 7,
  "page": 1,
  "size": 2,
  "pages": 4
}
```

## 4. Organigrama (solo lectura, para el visualizador)

### Árbol de áreas con sus puestos

`GET /api/v1/org/organigrama` → **200**

Las áreas se anidan en `subareas`. La línea de mando entre puestos va en `reporta_a_puesto_id` (puede cruzar áreas). Ejemplo recortado.

Response:

```json
[
  {
    "id": 4,
    "nombre": "Conversemos",
    "tipo": "unidad_negocio",
    "area_padre_id": null,
    "puestos": [
      {
        "id": 7,
        "codigo": "CON-001",
        "nombre": "Gerente de Conversemos",
        "estado": "activo",
        "reporta_a_puesto_id": null
      }
    ],
    "subareas": [
      {
        "id": 5,
        "nombre": "Atención al Cliente",
        "tipo": "area",
        "area_padre_id": 4,
        "puestos": [
          {
            "id": 9,
            "codigo": "CON-003",
            "nombre": "Asesor de Atención",
            "estado": "activo",
            "reporta_a_puesto_id": 8
          },
          {
            "id": 8,
            "codigo": "CON-002",
            "nombre": "Supervisor de Atención",
            "estado": "activo",
            "reporta_a_puesto_id": 7
          }
        ],
        "subareas": []
      }
    ]
  }
]
```

## 5. Importación y exportación Excel/CSV

### Subir archivo → vista previa (no guarda nada)

`POST /api/v1/org/importacion/vista-previa` → **201**

Enviar `multipart/form-data` con el campo `archivo` (.xlsx o .csv, máx. 5 MB). Devuelve el lote con `errores` (fila, columna, motivo) y cada fila con `valido` y `accion` (`crear`/`actualizar`). Ejemplo recortado.

Request:

multipart/form-data, campo 'archivo'

Response:

```json
{
  "id": "5d1ca6fa-0f14-4301-9035-d7366e99f64a",
  "archivo_nombre": "S5_Dandy_Prueba_con_errores.xlsx",
  "formato": "xlsx",
  "estado": "vista_previa",
  "resumen": {
    "total_filas": 34,
    "filas_validas": 25,
    "filas_con_errores": 9,
    "total_errores": 9,
    "areas_a_crear": [
      "Comercial",
      "Postventa",
      "Tiendas Lima",
      "Ventas Corporativas",
      "Ventas Retail"
    ],
    "puestos_a_crear": 32,
    "puestos_a_actualizar": 0
  },
  "errores": [
    {
      "fila": 9,
      "columna": "codigo_puesto",
      "motivo": "Código repetido (ya usado en la fila 8)"
    },
    {
      "fila": 10,
      "columna": "puesto",
      "motivo": "Campo obligatorio"
    },
    {
      "fila": 12,
      "columna": "reporta_a",
      "motivo": "Un puesto no puede reportarse a sí mismo"
    },
    {
      "fila": 14,
      "columna": "reporta_a",
      "motivo": "El puesto 'COM-999' no existe ni está en el archivo"
    },
    {
      "fila": 19,
      "columna": "estado",
      "motivo": "Valor inválido. Use: activo o inactivo"
    },
    {
      "fila": 21,
      "columna": "area_padre",
      "motivo": "El área padre no existe ni aparece como 'area' en el archivo"
    },
    {
      "fila": 23,
      "columna": "funciones_principales",
      "motivo": "Obligatorio cuando se llenan datos del MOF"
    },
    {
      "fila": 29,
      "columna": "procesos_mapro",
      "motivo": "El proceso 'MAP-XXX-99' no existe"
    },
    {
      "fila": 31,
      "columna": "tipo_area",
      "motivo": "Valor inválido. Use: unidad_negocio, gerencia, departamento, area, equipo"
    }
  ],
  "filas": [
    {
      "fila": 2,
      "accion": null,
      "valido": true,
      "datos": {
        "codigo_puesto": "",
        "puesto": "",
        "area": "Comercial",
        "area_padre": "",
        "tipo_area": "unidad_negocio",
        "reporta_a": "",
        "estado": "",
        "mision": "",
        "funciones_principales": "",
        "responsabilidades": "",
        "competencias_blandas": "",
        "requisitos_minimos": "",
        "requisitos_deseables": "",
        "procesos_mapro": ""
      }
    },
    {
      "fila": 3,
      "accion": "crear",
      "valido": true,
      "datos": {
        "codigo_puesto": "COM-001",
        "puesto": "Gerente Comercial",
        "area": "Comercial",
        "area_padre": "",
        "tipo_area": "unidad_negocio",
        "reporta_a": "",
        "estado": "activo",
        "mision": "Dirigir la estrategia comercial",
        "funciones_principales": "Definir metas de venta; Aprobar descuentos",
        "responsabilidades": "Cumplimiento de la cuota",
        "competencias_blandas": "Liderazgo; Negociación",
        "requisitos_minimos": "Titulado en Administración; 5 años de experiencia",
        "requisitos_deseables": "MBA",
        "procesos_mapro": ""
      }
    },
    {
      "fila": 9,
      "accion": null,
      "valido": false,
      "datos": {
        "codigo_puesto": "COM-006",
        "puesto": "Ejecutivo Duplicado",
        "area": "Ventas Corporativas",
        "area_padre": "",
        "tipo_area": "",
        "reporta_a": "COM-002",
        "estado": "activo",
        "mision": "",
        "funciones_principales": "Vender",
        "responsabilidades": "",
        "competencias_blandas": "",
        "requisitos_minimos": "",
        "requisitos_deseables": "",
        "procesos_mapro": ""
      }
    }
  ],
  "created_at": "2026-12-04T01:51:43.145290Z",
  "confirmado_at": null
}
```

### Confirmar un lote con errores

`POST /api/v1/org/importacion/{lote_id}/confirmar` → **422**

No se guarda nada (todo o nada). Ejemplo recortado.

Response:

```json
{
  "error": {
    "codigo": "regla_de_negocio",
    "mensaje": "La carga tiene 9 error(es). No se guardó nada: corrija el archivo y vuelva a subirlo",
    "detalles": [
      {
        "fila": 9,
        "columna": "codigo_puesto",
        "motivo": "Código repetido (ya usado en la fila 8)"
      },
      {
        "fila": 10,
        "columna": "puesto",
        "motivo": "Campo obligatorio"
      },
      {
        "fila": 12,
        "columna": "reporta_a",
        "motivo": "Un puesto no puede reportarse a sí mismo"
      }
    ]
  }
}
```

### Confirmar un lote sin errores

`POST /api/v1/org/importacion/{lote_id}/confirmar` → **200**

Se vuelve a validar contra la base y se aplica en una sola transacción.

Response:

```json
{
  "id": "71a52b7f-441a-4d56-9b45-46bb688350af",
  "archivo_nombre": "S5_Dandy_Prueba_valida.xlsx",
  "formato": "xlsx",
  "estado": "confirmado",
  "resumen": {
    "total_filas": 34,
    "filas_validas": 34,
    "filas_con_errores": 0,
    "total_errores": 0,
    "areas_a_crear": [
      "Comercial",
      "Postventa",
      "Ventas Corporativas",
      "Ventas Retail"
    ],
    "puestos_a_crear": 33,
    "puestos_a_actualizar": 0
  },
  "errores": [],
  "filas": [
    {
      "fila": 2,
      "accion": null,
      "valido": true,
      "datos": {
        "codigo_puesto": "",
        "puesto": "",
        "area": "Comercial",
        "area_padre": "",
        "tipo_area": "unidad_negocio",
        "reporta_a": "",
        "estado": "",
        "mision": "",
        "funciones_principales": "",
        "responsabilidades": "",
        "competencias_blandas": "",
        "requisitos_minimos": "",
        "requisitos_deseables": "",
        "procesos_mapro": ""
      }
    },
    {
      "fila": 3,
      "accion": "crear",
      "valido": true,
      "datos": {
        "codigo_puesto": "COM-001",
        "puesto": "Gerente Comercial",
        "area": "Comercial",
        "area_padre": "",
        "tipo_area": "unidad_negocio",
        "reporta_a": "",
        "estado": "activo",
        "mision": "Dirigir la estrategia comercial",
        "funciones_principales": "Definir metas de venta; Aprobar descuentos",
        "responsabilidades": "Cumplimiento de la cuota",
        "competencias_blandas": "Liderazgo; Negociación",
        "requisitos_minimos": "Titulado en Administración; 5 años de experiencia",
        "requisitos_deseables": "MBA",
        "procesos_mapro": ""
      }
    }
  ],
  "created_at": "2026-12-04T01:51:43.188707",
  "confirmado_at": "2026-12-04T01:51:43.235667Z"
}
```

## 6. Errores

### Validación de campos (422)

`POST /api/v1/org/puestos` → **422**

Request:

```json
{
  "nombre": "",
  "area_id": 7
}
```

Response:

```json
{
  "error": {
    "codigo": "validacion",
    "mensaje": "Datos inválidos",
    "detalles": [
      {
        "campo": "nombre",
        "motivo": "String should have at least 1 character"
      }
    ]
  }
}
```

### Regla de negocio (422)

`PATCH /api/v1/org/puestos/{id}` → **422**

Request:

```json
{
  "reporta_a_puesto_id": 12
}
```

Response:

```json
{
  "error": {
    "codigo": "regla_de_negocio",
    "mensaje": "Un puesto no puede reportarse a sí mismo",
    "detalles": [
      {
        "campo": "reporta_a_puesto_id",
        "motivo": "igual al propio puesto"
      }
    ]
  }
}
```

### Conflicto (409)

`POST /api/v1/org/puestos` → **409**

Request:

```json
{
  "nombre": "X",
  "codigo": "GTH-001",
  "area_id": 7
}
```

Response:

```json
{
  "error": {
    "codigo": "conflicto",
    "mensaje": "Ya existe un puesto con el código 'GTH-001'",
    "detalles": []
  }
}
```

### Registro de otra empresa (404)

`GET /api/v1/org/puestos/{id}  (con X-Tenant-ID de otra empresa)` → **404**

Un id de otra empresa responde igual que uno inexistente.

Response:

```json
{
  "error": {
    "codigo": "no_encontrado",
    "mensaje": "Puesto 11 no encontrado",
    "detalles": []
  }
}
```

## 7. Columnas de la plantilla de importación

Ver la hoja **Instrucciones** de `entregas/S5_Dandy_Plantilla.xlsx`. Resumen: una fila = un puesto; `codigo_puesto` es la clave (si existe se actualiza); `reporta_a` usa el `codigo_puesto` del jefe; las listas del MOF se separan con `;`; una fila con `area` pero sin puesto solo crea el área. La exportación usa las mismas columnas, así que un archivo exportado se puede volver a importar.

## 8. Importar un perfil de puesto desde Word (S6-A6)

Se usan **los mismos endpoints** de la sección 5. Solo cambia el archivo: un `.docx` con **un perfil de puesto** (un puesto por documento).
El documento se convierte en una fila de la plantilla y pasa por la misma validación, vista previa y confirmación "todo o nada".

| Paso | Endpoint |
|---|---|
| Descargar la plantilla Word | `GET /api/v1/org/importacion/plantilla?formato=docx` → `plantilla_perfil_puesto.docx` |
| Subir el Word | `POST /api/v1/org/importacion/vista-previa` (multipart, campo `archivo`) → **201** lote con `formato: "docx"` |
| Confirmar | `POST /api/v1/org/importacion/{lote_id}/confirmar` → **200**, o **422** si hay errores (no se guarda nada) |

### Qué se lee del documento

- **Datos generales** en una tabla "Etiqueta | valor" o en párrafos "Etiqueta: valor":
  `Código del puesto`, `Puesto` (o Cargo, Denominación), `Área`, `Área superior` (o Unidad de negocio, Gerencia), `Tipo de área`, `Reporta a` (o Jefe inmediato), `Estado`.
- **Secciones**: un título reconocido abre la sección y las viñetas o párrafos siguientes son sus elementos.
  `Misión del puesto` (u Objetivo, Propósito), `Funciones principales`, `Responsabilidades`, `Competencias blandas`, `Requisitos mínimos`, `Requisitos deseables`, `Procesos MAPRO`.
  Se aceptan títulos numerados ("2. FUNCIONES"), en mayúsculas o sin tildes, y tablas "N° | Requisito" dentro de una sección.
- Lo que no se reconoce se ignora y se informa en `resumen.documento`.

### Ayudas para no perder datos

- **Sin código**: si existe **un** puesto con el mismo nombre, se actualiza ese puesto (aviso en `resumen.documento.avisos`). Un puesto nuevo necesita `Código del puesto`.
- **Puesto existente**: si el Word no trae área, jefe o estado, se conservan los actuales (en Excel, `reporta_a` vacío quita el jefe).
- **Reporta a** acepta el código o el **nombre** del jefe (si el nombre es único).
- `;` dentro de un elemento se cambia por `,` (es el separador de listas de la plantilla).

### Respuesta de la vista previa (extracto)

```json
{
  "formato": "docx",
  "estado": "vista_previa",
  "errores": [],
  "filas": [{"fila": 1, "accion": "actualizar", "valido": true,
             "datos": {"codigo_puesto": "MKT-002", "puesto": "Diseñador Gráfico", "area": "Diseño", "reporta_a": "MKT-001",
                       "funciones_principales": "Diseñar piezas para redes\nAdaptar piezas a cada formato", "...": "..."}}],
  "resumen": {
    "total_filas": 1, "puestos_a_crear": 0, "puestos_a_actualizar": 1, "...": "...",
    "documento": {
      "secciones_detectadas": ["funciones_principales"],
      "parrafos_ignorados": 0,
      "ejemplos_ignorados": [],
      "avisos": ["Sin código en el documento: se actualizará el puesto existente MKT-002"]
    }
  }
}
```

**Frontend:** mostrar `resumen.documento.avisos` y `secciones_detectadas` en la vista previa, para que GDH vea qué se entendió del Word antes de confirmar. Los errores usan `fila: 1` (el documento) y la `columna` del campo.

### Errores del archivo (422)

| Caso | Mensaje |
|---|---|
| `.doc` antiguo | "Formato .doc no soportado: guarde el documento como .docx" |
| No es un `.docx` válido | "El archivo no es un Word .docx válido..." |
| Zip que crece demasiado al descomprimir (> 50 MB) | "El documento es demasiado grande al descomprimirlo" |
| Documento sin datos reconocibles | "No se encontraron datos del puesto. Use la plantilla Word..." |
