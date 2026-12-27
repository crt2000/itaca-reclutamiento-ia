# Contrato propuesto · Informe por candidato (S9-1 ↔ S9-4)

Propuesta de **Dayana (S9-4, app)** para **S9-1 (backend)**. La app ya funciona con
datos de ejemplo (`USE_MOCK_INFORMES=true`, por defecto). Con `USE_MOCK_INFORMES=false`
usa estos endpoints. Si cambian, solo hay que ajustar
`lib/features/informes/data/informes_json.dart`.

El informe **no vuelve a llamar a la IA**. Se arma con datos ya calculados:
- el puntaje y el desglose por requisito (S8-2);
- el CV estructurado (S8-1);
- la decisión de GDH (S8-3).

## Quién puede verlo

| Rol | Acceso |
|---|---|
| Analista GDH | Todos los candidatos de su empresa |
| Gerente | Solo candidatos de convocatorias de su unidad (panel S9-3) |
| Otra empresa | `404` (nunca `403`, para no revelar que existe) |

## Endpoints

### `GET /api/v1/candidatos/{id}/informe` → 200

```json
{
  "candidato_id": "cand-001",
  "codigo": "POST-2026-0011",
  "nombre_completo": "Ana María Quispe Torres",
  "puesto": "Analista de Contenidos",
  "nivel": "alto",
  "puntaje": 92,
  "resumen": "Cumple los dos requisitos mínimos con holgura...",
  "decision": "pendiente",
  "cumplimiento": [
    {
      "requisito": "Bachiller en Comunicación o Periodismo",
      "tipo": "minimo",
      "resultado": "cumple",
      "puntos": 25, "peso": 25,
      "explicacion": "Bachiller en Ciencias de la Comunicación...",
      "evidencia": "Bachiller en Ciencias de la Comunicación – Universidad de Piura"
    }
  ],
  "fortalezas": [
    { "titulo": "Conocimientos de SEO", "detalle": "Tiene un curso de SEO y lo aplica...", "evidencia": "..." }
  ],
  "aspectos_a_explorar": [
    {
      "tema": "Manejo de herramientas de diseño (Canva, Figma)",
      "motivo": "Menciona Canva, pero no Figma ni otra herramienta de diseño.",
      "pregunta_sugerida": "Cuéntanos un caso concreto en el que aplicaste ..."
    }
  ],
  "alertas": [],
  "rubrica_version": "rubrica-c004-v1",
  "modelo": "evaluador-v1",
  "generado_en": "2026-12-28T14:30:00Z"
}
```

- `cumplimiento` tiene la misma forma que `evaluacion.criterios` del detalle del
  candidato (ver `docs/candidatos/CONTRATO_API_CANDIDATOS.md`).
- `decision`: `pendiente` | `pasa` | `no_pasa`.
- `nivel`: `alto` | `medio` | `bajo`.

### `GET /api/v1/candidatos/{id}/informe.pdf` → 200 `application/pdf`

- Es el mismo contenido que el JSON, en una o más páginas A4.
- Debe traer la cabecera `Content-Disposition: attachment; filename="Informe_<Apellido>_<codigo>.pdf"`.

### Errores (formato común `{"error": {"mensaje": "..."}}`)

| Código | Cuándo |
|---|---|
| 404 | El candidato no existe o es de otra empresa |
| 409 | El CV todavía no se evaluó: "El informe estará listo cuando termine la evaluación del CV." |

## Reglas propuestas (las usa la app en modo de ejemplo: `ArmadorInforme`)

1. **Nivel de correspondencia**
   - Si no cumple **algún mínimo** → `bajo`, aunque sume puntos.
   - Si cumple todos los mínimos: `alto` con puntaje ≥ 80; `medio` con 60–79; `bajo` con menos de 60.
2. **Fortalezas** = requisitos con resultado `cumple`, con su explicación y evidencia.
3. **Aspectos a explorar** = requisitos `parcial`, `no_cumple` o `sin_evidencia`, primero los
   mínimos. Cada uno lleva una **pregunta abierta** sugerida para la entrevista.
4. Cada requisito aparece **una sola vez**, como fortaleza o como aspecto a explorar.
5. La IA ordena y explica. **La decisión es de GDH y del gerente**: el informe no
   recomienda descartar a nadie.
6. Datos personales (Ley N.º 29733): el PDF lleva el aviso de uso exclusivo para el proceso.
