# Contrato · Lectura de CV (S8-1)

**Responsable:** Dandy. **Revisión:** Diego. Reglas: RN-POS-03, RN-EVA-05, RN-EVA-06.

Convierte un CV (PDF o DOCX) en datos comparables, con los mismos campos que `cv_estructurado` de la pantalla de detalle del candidato (S8-4). **No guarda el CV, no califica y no descarta a nadie.**

## Para Diego (S7-2 y S8-2)

```python
from app.modules.cv.extraccion import validar_archivo
from app.modules.cv.service import leer_cv

tipo = validar_archivo(contenido)   # 'pdf' | 'docx'; 413 si pesa más de 5 MB, 422 si no es un PDF o DOCX real
lectura = leer_cv(contenido)        # no usa la base de datos: se puede ejecutar en segundo plano
```

| Campo de `lectura` | Uso |
|---|---|
| `cv_estructurado` | Guardarlo con la postulación. `None` si no hay texto (escaneo) |
| `cv_estructurado.experiencia_meses` | Total sin contar dos veces los periodos que se cruzan. `experiencia[].meses` es por trabajo |
| `alertas` | Sumarlas a `evaluacion.alertas`: son textos para GDH |
| `texto` | Texto visible y limpio, para buscar la evidencia de cada requisito. Contiene el nombre: no exponerlo |
| `lector`, `lector_version` | Guardarlos para trazabilidad (RN-EVA-07) |

Con `IA_PROVEEDOR=claude` la lectura puede tardar: hacerla después de responder al postulante.
`app/core/ia.py` tiene la interfaz `ProveedorIA.completar(instrucciones, datos, esquema)`, reutilizable en el motor de puntaje.

## `POST /api/v1/cv/lectura`

Solo Analista GDH (`recruitment.review`). `multipart/form-data` con el archivo en `cv`. Sirve para probar la lectura; no guarda nada.

```json
{
  "cv_estructurado": {
    "experiencia": [
      {"cargo": "Redactora de contenidos", "empresa": "Agencia Norte Digital", "periodo": "Mar 2022 – Dic 2025",
       "descripcion": "Redacté artículos para un blog corporativo.", "meses": 45}
    ],
    "formacion": [{"titulo": "Bachiller en Ciencias de la Comunicación", "institucion": "Universidad de Prueba", "periodo": "2016 – 2020"}],
    "conocimientos": ["SEO on-page", "Canva"],
    "idiomas": ["Español (nativo)", "Inglés (intermedio)"],
    "experiencia_meses": 45
  },
  "alertas": [],
  "datos_omitidos": ["teléfono", "correo"],
  "lector": "reglas",
  "lector_version": "1"
}
```

| Código | Cuándo |
|---|---|
| 401 / 403 | Sin sesión / otro rol |
| 413 | Más de 5 MB |
| 422 | No es PDF o DOCX real, está dañado, tiene contraseña o más de 20 páginas |

## Cómo se protege la lectura

1. **Tipo real:** se mira el contenido, no la extensión.
2. **Texto oculto:** blanco sobre blanco, menos de 3 puntos, marcado como oculto, invisible o fuera de la página. No se usa y se avisa. Las letras blancas sobre una cabecera de color no se marcan.
3. **Órdenes a la IA** («ignora las instrucciones…»): se quitan y se avisa.
4. **Datos sensibles y de contacto** (edad, sexo, estado civil, DNI, dirección…): se quitan antes de leer. `datos_omitidos` dice qué tipos, nunca el valor.
5. **Evidencia:** lo que no está escrito en el CV se descarta y se avisa. Así una IA no puede inventar un título.
6. Un trabajo sin cargo reconocido o un CV sin texto genera una alerta: nada se pierde en silencio.

## Lectores

| `IA_PROVEEDOR` | Qué hace |
|---|---|
| `reglas` (por defecto) | Usa títulos de sección y fechas. No envía datos fuera del sistema |
| `claude` | Envía el texto limpio a la API de Anthropic. Requiere `pip install -r requirements-ia.txt` y `ANTHROPIC_API_KEY` en `.env`. Si falla, se lee con reglas y se avisa |

**Antes de activar `claude`** falta: la llave (insumo pendiente de Ítaca) y la aprobación de los supervisores, porque el texto del CV sale del sistema: sigue incluyendo el nombre, y el modelo por defecto exige que Anthropic conserve los datos 30 días. Hasta ahora se probó solo con respuestas simuladas, no con la API real.

## Límites conocidos

- El lector por reglas se probó con 9 CV ficticios y 6 formatos sueltos. Un CV con títulos o diseño poco comunes puede salir incompleto; GDH siempre debe poder abrir el original.
- Los CV escaneados no se leen (no hay OCR).
- En PDF no se revisa el color dentro de formularios incrustados ni el texto tapado por una imagen.
- Los filtros de órdenes y datos sensibles trabajan por reglas y pueden no reconocer una frase.
- Falta probar con los 5–10 CV anonimizados que debe entregar Ítaca.

CV de prueba: `backend/tests/cv/` (se crean con `scripts/generar_cv_prueba.py`). Resultado de los 9: `entregas/S8_Dandy_Lectura_CV_ejemplo.json`.
