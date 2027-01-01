# Contrato propuesto · API pública de postulación (S7-2 ↔ S7-3)

**Estado:** PROPUESTA del frontend (Dayana, S7-3) para que el backend (Diego, S7-2) la confirme o la cambie.
Si cambia, en Flutter solo se ajustan `frontend/root_crew_mof/lib/features/postulacion/data/postulacion_json.dart`
y `postulacion_api.dart`.

Mientras no exista la API, la app usa datos de ejemplo (`USE_MOCK_POSTULACION=true`, valor por defecto).

## Reglas (guía S7-2 y reglas de negocio)

- **Sin login.** La empresa sale de la convocatoria, no de un token.
- Solo convocatorias en estado `publicada` (otra → 404).
- **Consentimiento obligatorio** y se guarda su **versión**. Sin consentimiento → 422.
- **CV:** PDF o DOCX, máximo 5 MB, validando el **tipo real** del archivo (firma `%PDF` o ZIP), no solo la extensión → 422 / 413.
- Respuestas obligatorias a las preguntas del puesto (las configura GDH en S8-5, Edu) → 422.
- Una postulación por documento y convocatoria → 409.
- Límite de envíos por IP con Redis → 429.
- Devuelve un **código de seguimiento** (`POST-AAAA-NNNN`) que usa el seguimiento público (S7-4, Edu).
- Fuente (`?f=linkedin`, `?f=facebook`…) del enlace público (S7-1, Isabel) para medir de dónde llegan.

## Endpoints

Prefijo: `/api/v1/public/convocatorias`. Errores con el formato común `{"error": {"codigo", "mensaje", "detalles"}}`.

| Método | Ruta | Respuesta |
|---|---|---|
| GET | `/public/convocatorias` | 200 `{"items": [OfertaPublica]}` (solo publicadas, más recientes primero) |
| GET | `/public/convocatorias/{id}` | 200 `OfertaPublica` · 404 si no existe o no está publicada |
| POST | `/public/convocatorias/{id}/postulaciones` | 201 `Confirmacion` · multipart (ver abajo) |

### `OfertaPublica`

```json
{
  "id": "c-004",
  "titulo": "Analista de Contenidos – Grupo Ítaca",
  "puesto": "Analista de Contenidos",
  "empresa": "Grupo Ítaca",
  "unidad": "Marketing",
  "ubicacion": "Piura",
  "modalidad": "Híbrido",
  "vacantes": 1,
  "descripcion": "Texto para bolsa de trabajo publicado por GDH (texto plano)",
  "publicada_en": "2026-12-18T15:00:00Z",
  "cierra_en": "2027-01-15T23:59:00Z",
  "preguntas": [
    {"id": "p-1", "texto": "¿Tienes disponibilidad...?", "tipo": "si_no", "obligatoria": true, "opciones": []},
    {"id": "p-2", "texto": "¿Cuántos años...?", "tipo": "opcion_multiple", "obligatoria": true,
     "opciones": ["Menos de 1 año", "1 a 2 años", "3 a 5 años", "Más de 5 años"]}
  ],
  "consentimiento": {"version": "2026-12-v1", "texto": "Autorizo a ... Ley N.º 29733 ..."}
}
```

`tipo`: `texto_corto` | `texto_largo` | `si_no` | `opcion_multiple` (mismos valores que la configuración del puesto, S8-5).
No incluye datos internos: ni motivo de la solicitud, ni pesos de requisitos, ni puntajes.

### `POST /public/convocatorias/{id}/postulaciones` (multipart/form-data)

| Campo | Contenido |
|---|---|
| `datos` | Texto JSON (abajo) |
| `cv` | Archivo PDF o DOCX (≤ 5 MB) |

```json
{
  "nombres": "Ana María",
  "apellidos": "Quispe Torres",
  "tipo_documento": "dni",
  "numero_documento": "12345678",
  "email": "ana@correo.com",
  "telefono": "987654321",
  "ciudad": "Piura",
  "respuestas": [
    {"pregunta_id": "p-1", "respuesta": "si"},
    {"pregunta_id": "p-2", "respuesta": "1 a 2 años"}
  ],
  "consentimiento": {"aceptado": true, "version": "2026-12-v1"},
  "fuente": "linkedin"
}
```

`tipo_documento`: `dni` (8 dígitos) | `ce` | `pasaporte` (6–12 alfanuméricos). En `si_no` la respuesta es `si` o `no`.

### `Confirmacion` (201)

```json
{
  "codigo": "POST-2026-0101",
  "puesto": "Analista de Contenidos",
  "empresa": "Grupo Ítaca · Marketing",
  "recibida_en": "2026-12-27T15:30:00Z",
  "email": "ana@correo.com"
}
```

## Errores

| Código | Cuándo | Mensaje sugerido (lo ve el postulante) |
|---|---|---|
| 404 | Convocatoria inexistente o no publicada | Esta convocatoria ya no está disponible. |
| 409 | Mismo documento ya postuló a esta convocatoria | Ya postulaste a esta convocatoria con ese documento. |
| 413 | CV mayor a 5 MB | El CV pesa más de 5 MB. |
| 422 | Sin consentimiento, CV con tipo real inválido, datos o respuestas obligatorias faltantes | (detalle del campo) |
| 429 | Demasiados envíos desde la misma IP | Espera unos minutos e inténtalo otra vez. |

## Enlace público (S7-1)

La app abre directo el detalle para postular con: `https://<app>/?convocatoria=<id>&f=<fuente>`.
