# Contrato API · Convocatorias (S6-N2)

**Responsable:** Dandy. **Revisión:** Diego. **Base:** rama `feature/s6-n1-requerimientos-diego` (usa la tabla `requerimientos`).
**Fuentes:** guía por desarrollador S6-N2, contrato `docs/recruitment/CONTRATO_API_REQUERIMIENTOS.md` (sección «Consumo por Dandy»), regla RN-ORG-10.

Prefijo: `/api/v1/convocatorias`. Autenticación: `Authorization: Bearer <access_token>`. Errores con el formato común `{"error": {"codigo", "mensaje", "detalles"}}`.

## Qué hace

GDH toma una **solicitud de personal aprobada** y el sistema genera dos textos a partir del perfil del puesto (MOF):

- `texto_redes`: publicación corta para LinkedIn/Facebook (máx. 3000 caracteres).
- `texto_bolsa`: aviso completo para bolsas de trabajo (máx. 10000 caracteres), con el aviso de la Ley N.º 29733.

GDH puede editar los textos, enviarlos a revisión, devolverlos con comentario y publicarlos.

```
solicitud aprobada ──POST /convocatorias──▶ borrador ──/enviar-revision──▶ en_revision ──/publicar──▶ publicada
                                               ▲                                │
                                               └──────────/devolver─────────────┘
```

## Reglas

| Regla | Detalle | Error |
|---|---|---|
| Solo solicitudes aprobadas | `requerimiento.estado == 'aprobada'` | 409 |
| Una convocatoria por solicitud | Para cambiar textos se edita o se regenera | 409 |
| Perfil congelado | Se genera desde `perfil_snapshot` de la solicitud, no desde el MOF vigente. Regenerar da el mismo resultado aunque el MOF cambie | — |
| Motivo interno | El `motivo` de la solicitud nunca aparece en los textos | — |
| Editar | Solo en `borrador` o `en_revision`. `editado=true` si GDH cambió un texto | 409 |
| Regenerar | Solo en `borrador`. Reemplaza los textos y deja `editado=false` | 409 |
| Publicar con perfil cambiado | Si `perfil_desactualizado=true`, enviar `{"perfil_revisado": true}` | 409 |
| Publicada es final | No se edita, regenera ni devuelve | 409 |
| Aislamiento | Solo datos de la empresa del token; otra empresa ve 404 | 404 |
| Auditoría | Cada cambio de campo queda en `org_auditoria` con `entidad='convocatoria'` (acciones `crear`, `editar`, `publicar`) | — |

## Permisos

Se reutilizan los permisos de S6-N1 (no hay permisos nuevos ni cambios en la matriz RBAC):

| Rol | Permiso | Puede |
|---|---|---|
| `analista_gdh` | `recruitment.review` + `recruitment.read` | Todo: generar, editar, regenerar, revisar, publicar, consultar |
| `gerente_unidad` | `recruitment.read` | Solo consultar las convocatorias de **su unidad** |
| `admin_empresa`, `postulante` | — | 403 |

## Endpoints

| Método | Ruta | Rol | Cuerpo | Respuesta |
|---|---|---|---|---|
| POST | `/convocatorias` | GDH | `{"requerimiento_id": "<uuid>"}` | 201 `ConvocatoriaOut` |
| GET | `/convocatorias?estado=&requerimiento_id=&page=&size=` | GDH, gerente | — | 200 página de `ConvocatoriaOut` |
| GET | `/convocatorias/{id}` | GDH, gerente | — | 200 `ConvocatoriaOut` |
| PATCH | `/convocatorias/{id}` | GDH | `titulo` (5–200), `texto_redes` (20–3000), `texto_bolsa` (50–10000); al menos uno, sin null | 200 |
| POST | `/convocatorias/{id}/regenerar` | GDH | — | 200 |
| POST | `/convocatorias/{id}/enviar-revision` | GDH | — | 200 |
| POST | `/convocatorias/{id}/devolver` | GDH | `{"comentario_revision": "..."}` (obligatorio) | 200 |
| POST | `/convocatorias/{id}/publicar` | GDH | opcional `{"perfil_revisado": true}` | 200 |
| GET | `/convocatorias/{id}/historial` | GDH, gerente | — | 200 página de auditoría |

## `ConvocatoriaOut`

```json
{
  "id": "uuid",
  "tenant_id": "uuid",
  "requerimiento_id": "uuid",
  "unidad_id": 1,
  "puesto_id": 3,
  "puesto_nombre": "Diseñador Gráfico",
  "estado": "borrador",
  "titulo": "Diseñador Gráfico – Diseño y Contenido",
  "texto_redes": "📢 ¡En Grupo Ítaca (demo) buscamos Diseñador Gráfico! ...",
  "texto_bolsa": "Diseñador Gráfico – Diseño y Contenido\n\nEmpresa: ...",
  "cantidad": 2,
  "fecha_requerida": "2027-01-09",
  "perfil_version": 1,
  "perfil_actual_version": 1,
  "perfil_desactualizado": false,
  "generador": "plantilla",
  "generador_version": "1",
  "editado": false,
  "comentario_revision": null,
  "creado_por": "uuid",
  "publicado_por": null,
  "publicado_en": null,
  "created_at": "2026-12-10T15:00:00Z",
  "updated_at": "2026-12-10T15:00:00Z"
}
```

- `cantidad` y `fecha_requerida` vienen de la solicitud.
- `perfil_actual_version` y `perfil_desactualizado` se calculan al consultar, comparando el MOF vigente con el `perfil_snapshot` de la solicitud. **Frontend:** si `perfil_desactualizado=true`, mostrar un aviso a GDH antes de publicar.
- Los textos son **texto plano** con saltos de línea (`\n`) y emojis. Mostrarlos tal cual (no como HTML).

Ejemplos completos generados por la API: `entregas/S6_Dandy_Convocatorias_ejemplo.json`.

## Generador intercambiable

`app/modules/convocatorias/generador.py` define la interfaz `Generador` (`nombre`, `version`, `generar(Entrada) -> Resultado`).
Hoy se usa `GeneradorPlantilla`: determinista, sin servicios externos, sin enviar datos fuera del sistema.
Para usar un proveedor de IA se agrega otra clase con el mismo método y se devuelve en `obtener_generador()`: no cambian rutas, tablas ni frontend. Cada convocatoria guarda `generador` y `generador_version` para saber con qué se produjo.

## Pendiente (no incluido en S6-N2)

- Enlace público con parámetro de fuente (`?f=linkedin`) y pieza gráfica con logo y color de la empresa: **S7-1**.
- Elegir el proveedor de IA (y su clave) con el equipo y los supervisores.
- Generar con los **MOF reales** cuando Ítaca los entregue (los ejemplos usan los MOF de `app/seed.py`).
