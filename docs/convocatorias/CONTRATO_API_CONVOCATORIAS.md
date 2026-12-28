# Contrato API · Convocatorias (S6-N2 y S7-1)

**Responsable:** Dandy. **Revisión:** Diego. Usa la tabla `requerimientos` (S6-N1).
**Fuentes:** guía por desarrollador S6-N2, contrato `docs/recruitment/CONTRATO_API_REQUERIMIENTOS.md` (sección «Consumo por Dandy»), regla RN-ORG-10.

Prefijo: `/api/v1/convocatorias`. Autenticación: `Authorization: Bearer <access_token>`. Errores con el formato común `{"error": {"codigo", "mensaje", "detalles"}}`.

## Qué hace

GDH toma una **solicitud de personal aprobada** y el sistema genera dos textos a partir del perfil del puesto (MOF):

- `texto_redes`: publicación corta para LinkedIn/Facebook (máx. 3000 caracteres).
- `texto_bolsa`: aviso completo para bolsas de trabajo (máx. 10000 caracteres), con el aviso de la Ley N.º 29733.

GDH puede editar los textos, enviarlos a revisión, devolverlos con comentario y publicarlos.

```
solicitud aprobada ──POST /convocatorias──▶ borrador ──/enviar-revision──▶ en_revision ──/publicar──▶ publicada ──/cerrar──▶ cerrada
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
| Publicada no se edita | Tampoco se regenera ni se devuelve; solo se cierra | 409 |
| Texto no discriminatorio (RN-CON-02) | No se publica si `alertas_texto` tiene elementos (edad, sexo, estado civil, foto, apariencia…). `detalles` indica el campo y la frase | 422 |
| Cerrada es final (RN-CON-04) | Sin enlaces ni pieza. La API de postulación (S7-2) debe aceptar solo `estado == 'publicada'` | 409 |
| Aislamiento | Solo datos de la empresa del token; otra empresa ve 404 | 404 |
| Auditoría | Cada cambio de campo queda en `org_auditoria` con `entidad='convocatoria'` (acciones `crear`, `editar`, `publicar`, `cerrar`) | — |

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
| POST | `/convocatorias/{id}/cerrar` | GDH | — | 200 |
| GET | `/convocatorias/{id}/enlaces` | GDH, gerente | — | 200 enlaces por canal (solo `publicada`) |
| GET | `/convocatorias/{id}/pieza?formato=` | GDH, gerente | `cuadrada` (1080×1080), `historia` (1080×1920) u `horizontal` (1200×627) | 200 `image/png` |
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
  "cerrado_por": null,
  "cerrado_en": null,
  "alertas_texto": [],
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

## Publicación (S7-1)

### `GET /convocatorias/{id}/enlaces`

```json
{
  "convocatoria_id": "uuid",
  "enlaces": [
    {"fuente": "linkedin", "nombre": "LinkedIn", "url": "https://app.example.test/?convocatoria=<uuid>&f=linkedin"}
  ]
}
```

- `fuente`: `linkedin`, `facebook`, `instagram`, `whatsapp`, `bolsa`, `correo`. La app envía ese valor en `fuente` al postular, para medir de dónde llegan (RN-CON-03).
- La dirección sale de `APP_PUBLIC_URL` (`.env`). Vacía con `DEMO_MODE=true` usa `http://localhost:8080`; vacía o inválida fuera de demo responde 503, para no publicar un enlace roto.

### Pieza gráfica y marca

Muestra logo (o nombre de la empresa), puesto, área, vacantes, requisitos mínimos y funciones que entren completos. Si aún no está publicada, el pie dice «BORRADOR: no publicar». Los requisitos discriminatorios del MOF no se dibujan.

El admin de la empresa configura la marca con la API existente, `PUT /api/v1/configuracion/empresa/marca`:

```json
{"valor": {"color_primario": "#1F4E79", "logo_base64": "<PNG o JPG en base64, máximo 1 MB>"}}
```

La migración `convocatorias_0002` crea la clave base `marca`. Un color o logo inválido responde 422 al pedir la pieza.

### Para el frontend

- `estado` tiene un valor nuevo: `cerrada`. Agregarlo a `EstadoConvocatoria`: hoy un estado desconocido se muestra como «Borrador».
- Mostrar `alertas_texto` al editar, antes de que GDH intente publicar. La detección es por reglas y no reemplaza la lectura de GDH.

Ejemplos: `entregas/S7_Dandy_Publicacion_ejemplo.json` y `entregas/S7_Dandy_Pieza_*.png` (`scripts/generar_publicacion_s7.py`).

## Pendiente

- API pública de la oferta y de postulación (`/public/convocatorias`): **S7-2**. El enlace ya abre la app, pero la oferta real se ve cuando exista esa API.
- Fecha de cierre automática (`cierra_en` del contrato de postulación): hoy GDH cierra a mano.
- Elegir el proveedor de IA (y su clave) con el equipo y los supervisores.
- Generar con los **MOF reales** cuando Ítaca los entregue (los ejemplos usan los MOF de `app/seed.py`).
