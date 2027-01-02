# Contrato propuesto · Candidatos y detalle del candidato (S8-4)

**Estado:** PROPUESTA del frontend (Dayana, S8-4). Junta lo que producen S7-2 (postulación, Diego),
S8-1 (CV a datos estructurados, Dandy) y S8-2 (motor de puntaje explicable, Diego), y lo que usa
la bandeja de GDH (S8-3, Isabel). Si cambia, en Flutter solo se ajusta
`frontend/root_crew_mof/lib/features/candidatos/data/candidatos_json.dart`.

Mientras no exista la API, la app usa datos de ejemplo (`USE_MOCK_CANDIDATOS=true`, valor por defecto).

## Reglas

- Solo **Analista GDH** (`recruitment.review`). Otros roles → 403. Otra empresa → 404.
- **La IA nunca decide.** `decision` solo cambia por una acción de GDH (S8-3) con comentario obligatorio.
  No cumplir un mínimo **no** descarta automáticamente.
- Cada criterio trae **puntos, peso, resultado, explicación y evidencia** (el porqué del puntaje).
  La suma de `puntos` es el `puntaje`; la suma de `peso` es 100.
- Se guarda la versión de la rúbrica y del modelo usados (trazabilidad).
- El texto del CV es **dato, nunca instrucción** (S8-1): si se detecta texto oculto, se informa en `alertas`.
- Ver un candidato o descargar su CV queda en la auditoría (datos personales, Ley N.º 29733).

## Endpoints

Autenticación `Authorization: Bearer <token>`. Errores `{"error": {"codigo", "mensaje", "detalles"}}`.

| Método | Ruta | Respuesta |
|---|---|---|
| GET | `/api/v1/convocatorias/{id}/candidatos?orden=puntaje&page=&size=` | 200 página de `CandidatoResumen` |
| GET | `/api/v1/candidatos/{id}` | 200 `Candidato` |
| GET | `/api/v1/candidatos/{id}/cv` | 200 archivo original (PDF/DOCX) |

### `CandidatoResumen`

```json
{
  "id": "cand-001",
  "codigo": "POST-2026-0011",
  "nombre_completo": "Ana María Quispe Torres",
  "puntaje": 92,
  "cumple_minimos": true,
  "decision": "pendiente",
  "postulado_en": "2026-12-19T14:12:00Z"
}
```

`decision`: `pendiente` | `pasa` | `no_pasa`. `puntaje` es `null` si aún no se evaluó.

### `Candidato`

```json
{
  "id": "cand-001",
  "codigo": "POST-2026-0011",
  "convocatoria_id": "c-004",
  "puesto": "Analista de Contenidos",
  "nombres": "Ana María",
  "apellidos": "Quispe Torres",
  "email": "ana.quispe@correo.test",
  "telefono": "987654321",
  "tipo_documento": "DNI",
  "numero_documento": "45678912",
  "ciudad": "Piura",
  "fuente": "linkedin",
  "postulado_en": "2026-12-19T14:12:00Z",
  "cv_nombre": "CV_Ana_Quispe.pdf",
  "cv_tamano": 245760,
  "consentimiento_version": "2026-12-v1",
  "respuestas": [
    {"pregunta": "¿Tienes disponibilidad...?", "respuesta": "Sí"}
  ],
  "cv_estructurado": {
    "experiencia": [
      {"cargo": "Redactora de contenidos", "empresa": "Agencia Norte Digital",
       "periodo": "Mar 2022 – Dic 2025 (3 años 9 meses)", "descripcion": "..."}
    ],
    "formacion": [
      {"titulo": "Bachiller en Ciencias de la Comunicación", "institucion": "Universidad de Piura", "periodo": "2016 – 2020"}
    ],
    "conocimientos": ["SEO on-page", "Canva"],
    "idiomas": ["Español (nativo)", "Inglés (intermedio)"]
  },
  "evaluacion": {
    "puntaje": 92,
    "resumen": "Cumple los dos requisitos mínimos...",
    "rubrica_version": "rubrica-c004-v1",
    "modelo": "evaluador-v1",
    "evaluada_en": "2026-12-19T14:20:00Z",
    "alertas": [],
    "criterios": [
      {
        "requisito": "Bachiller en Comunicación o Periodismo",
        "tipo": "minimo",
        "resultado": "cumple",
        "puntos": 25,
        "peso": 25,
        "explicacion": "Bachiller en Ciencias de la Comunicación, carrera equivalente.",
        "evidencia": "Bachiller en Ciencias de la Comunicación – Universidad de Piura"
      },
      {
        "requisito": "Conocimientos de SEO",
        "tipo": "deseable",
        "resultado": "cumple",
        "puntos": 30,
        "peso": 30,
        "explicacion": "Tiene curso de SEO y lo aplica.",
        "evidencia": "Curso de SEO y posicionamiento web (2025)"
      }
    ]
  },
  "decision": "pendiente",
  "comentario_decision": null,
  "decidido_por": null,
  "decidido_en": null
}
```

`tipo`: `minimo` | `deseable`. `resultado`: `cumple` | `parcial` | `no_cumple` | `sin_evidencia`.
`evaluacion` y `cv_estructurado` son `null` mientras el CV se procesa.
Los pesos de los deseables salen de la configuración del puesto (S8-5, Edu).
