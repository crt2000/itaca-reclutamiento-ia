# Contrato propuesto · Indicadores y terna (S9-2)

**Responsable:** Dandy. **Revisión:** Diego. Lo usan S9-5 (tablero, Edu) y S9-3 (panel del gerente, Isabel).

> **Estado: los endpoints todavía NO existen.** Necesitan las postulaciones (S7-2) y el puntaje (S8-2), que aún no están en `develop`.
> Ya están listos y probados el cálculo y las reglas (`backend/app/modules/indicadores/`). Con este contrato y `ejemplo_indicadores.json`, el frontend puede avanzar con datos de ejemplo.

Errores: `{"error": {"codigo", "mensaje", "detalles"}}`. Otra empresa → 404.

## `GET /api/v1/indicadores` → 200

Filtros opcionales: `convocatoria_id`, `desde` y `hasta` (fecha de publicación, `AAAA-MM-DD`).

| Rol | Ve |
|---|---|
| Admin empresa, Analista GDH | Toda su empresa |
| Gerente | Solo las convocatorias de su unidad |
| Superadmin, postulante | 403 |

Respuesta completa: [`ejemplo_indicadores.json`](ejemplo_indicadores.json). Una prueba comprueba que el ejemplo es el resultado real del cálculo.

```json
{
  "resumen": {"convocatorias": 3, "postulantes": 14, "con_terna": 1, "dias_solicitud_a_terna": 18.5, "dias_publicacion_a_terna": 14.5},
  "convocatorias": [{"convocatoria_id": "…", "titulo": "Analista de Contenidos", "estado": "cerrada", "postulantes": 8, "evaluados": 8,
    "cumplen_minimos": 5, "revisados": 6, "pasan": 4, "en_terna": 3, "terna_en": "2026-12-19T21:00:00Z",
    "dias_solicitud_a_terna": 18.5, "dias_publicacion_a_terna": 14.5}],
  "fuentes": [{"fuente": "linkedin", "postulantes": 6, "evaluados": 5, "cumplen_minimos": 4, "porcentaje_cumplen": 80.0,
    "puntaje_promedio": 71.4, "en_terna": 2, "pocos_datos": false}]
}
```

- **Tiempo hasta la terna:** días hasta la primera vez que el gerente la confirma. Se mide desde la solicitud enviada y desde la publicación. `null` si no hay terna.
- **`fuente`:** el valor de `?f=` del enlace público (S7-1): `linkedin`, `facebook`, `instagram`, `whatsapp`, `bolsa`, `correo`. Sin `?f=` → `directo`.
- **Orden de `fuentes`:** mayor porcentaje de evaluados que cumplen los mínimos. Con menos de 5 evaluados, `pocos_datos` es `true` y la fuente va al final: conviene mostrarla en gris.
- Las listas ya vienen ordenadas. No hay datos personales en la respuesta.

## `PUT /api/v1/convocatorias/{id}/terna` → 200

El gerente de la unidad marca a quiénes entrevistar. Reemplaza la lista completa.

```json
{"candidatos": ["3f0c…", "9ab2…", "c771…"]}
```

Responde `{"convocatoria_id", "candidatos": [CandidatoResumen], "elegido_por", "elegido_en"}`. `CandidatoResumen` es el de `docs/candidatos` (S8-4).

| Código | Cuándo |
|---|---|
| 403 | No es gerente |
| 404 | La convocatoria no es de su unidad o de su empresa |
| 409 | La convocatoria no se ha publicado |
| 422 | Lista vacía, candidatos repetidos, de otra convocatoria, o que GDH no marcó como «pasa» |

`GET /api/v1/convocatorias/{id}/terna` devuelve lo mismo; también lo puede consultar GDH.

**Reglas:** el gerente elige y la contratación la decide una persona (RN-INF-02). Solo se elige entre quienes GDH ya aprobó (RN-EVA-03). El puntaje no bloquea a nadie. Cada cambio queda en la auditoría.

## Qué se necesita de S7-2 y S8-2 (Diego)

| Dato por postulación | Tipo |
|---|---|
| `id`, `convocatoria_id`, `tenant_id` | — |
| `fuente` | uno de los valores de arriba, o `null` |
| `puntaje`, `cumple_minimos` | `null` mientras no se evalúa |
| `decision` | `pendiente` \| `pasa` \| `no_pasa` |

Con esa tabla, S9-2 agrega la tabla de la terna, los endpoints y sus pruebas de permisos.

## Preguntas abiertas

1. **GDH:** ¿la terna tiene un máximo? El glosario solo dice «candidatos que el gerente elige entrevistar»; se propone no exigir exactamente 3.
2. **GDH:** ¿el tiempo oficial se cuenta desde la solicitud o desde la publicación? Por ahora se dan los dos.
