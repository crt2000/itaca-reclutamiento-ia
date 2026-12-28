"""S8-1: lee los CV ficticios de tests/cv y guarda el resultado y el OpenAPI en entregas/.

    python scripts/generar_lectura_cv_s8.py
"""
import json
import sys
from datetime import date
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / 'backend'))

from app.main import app  # noqa: E402
from app.modules.cv.lectores import LectorReglas  # noqa: E402
from app.modules.cv.schemas import LecturaOut  # noqa: E402
from app.modules.cv.service import leer_cv  # noqa: E402

HOY = date(2026, 12, 28)  # fija, para que "a la actualidad" dé siempre el mismo resultado


def guardar(nombre, dato):
    (RAIZ / 'entregas' / nombre).write_text(json.dumps(dato, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')


def main():
    lecturas = {}
    for ruta in sorted((RAIZ / 'backend' / 'tests' / 'cv').iterdir()):
        lecturas[ruta.name] = LecturaOut.model_validate(leer_cv(ruta.read_bytes(), LectorReglas(), HOY), from_attributes=True).model_dump()
    guardar('S8_Dandy_Lectura_CV_ejemplo.json', {'nota': 'Personas y empresas ficticias.', 'fecha_de_calculo': str(HOY), 'lecturas': lecturas})
    guardar('S8_Dandy_API.json', app.openapi())
    for nombre, r in lecturas.items():
        cv = r['cv_estructurado']
        print(f"{nombre}: {len(cv['experiencia']) if cv else 0} trabajos, {len(r['alertas'])} alertas")


if __name__ == '__main__':
    main()
