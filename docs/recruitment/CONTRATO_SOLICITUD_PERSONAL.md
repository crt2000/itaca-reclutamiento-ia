# Contrato propuesto · Solicitud de personal (S6-N1 ↔ S6-N3)

**Estado:** PROPUESTA del frontend (Dayana) para que el backend (Diego, S6-N1) la confirme o la cambie.
Si cambia, en Flutter solo se ajustan `lib/features/recruitment/data/solicitudes_json.dart` y las rutas.

Mientras no exista la API, la app usa datos de ejemplo (`USE_MOCK_SOLICITUDES=true`, valor por defecto).

## Reglas (de la guía S6-N1)

- Solo el **Gerente de Unidad** crea solicitudes, y solo de **puestos de su unidad** (otro puesto → 404).
- El puesto debe tener ficha MOF (si no, la convocatoria no se puede generar) → 422.
- Estados: `borrador` → `enviada` → `aprobada` | `observada` (los dos últimos los decide GDH, con comentario obligatorio al observar).
- Se guarda `perfil_version` (versión del MOF al momento de pedir).
- Cada cambio se audita.

## Endpoints

Todos con `Authorization: Bearer <token>`; la empresa sale del token.

### `POST /api/v1/requerimientos` → 201 (crea en `borrador`)

```json
{
  "puesto_id": 3,
  "motivo": "Reemplazo por renuncia de la titular a fin de mes.",
  "cantidad": 1,
  "fecha_requerida": "2027-01-15",
  "perfil_version": 1
}
```

### `POST /api/v1/requerimientos/{id}/enviar` → 200 (pasa a `enviada`)

Sin cuerpo.

### `GET /api/v1/requerimientos?mias=true&page=1&size=100` → 200

Paginado como el resto de la API: `{"items": [...], "total", "page", "size", "pages"}`.
`mias=true`: solo las del usuario del token (lo usa el gerente).

### Respuesta de una solicitud

```json
{
  "id": 12,
  "puesto_id": 3,
  "puesto_nombre": "Community Manager",
  "area_nombre": "Marketing",
  "motivo": "Reemplazo por renuncia de la titular a fin de mes.",
  "cantidad": 1,
  "fecha_requerida": "2027-01-15",
  "estado": "enviada",
  "perfil_version": 1,
  "solicitante_nombre": "Gerente Demo",
  "comentario_gdh": null,
  "created_at": "2026-12-10T15:30:00Z"
}
```

### Errores

Formato normalizado del backend: `{"error": {"codigo": "...", "mensaje": "...", "detalles": [...]}}`.

| Código | Cuándo |
|---|---|
| 401 | Sin sesión o token vencido |
| 403 | El rol no puede solicitar personal |
| 404 | El puesto no existe o no es de la unidad del gerente |
| 409 | Se intenta enviar una solicitud que ya no está en `borrador` |
| 422 | Datos inválidos: cantidad fuera de 1–50, fecha anterior a hoy, motivo vacío, puesto sin MOF |
