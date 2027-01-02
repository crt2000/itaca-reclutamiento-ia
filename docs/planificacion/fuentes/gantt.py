"""Genera el Gantt en Excel a partir de datos.py."""
from openpyxl import Workbook
from openpyxl.styles import Alignment, Border, Font, PatternFill, Side
from openpyxl.utils import get_column_letter
from openpyxl.worksheet.datavalidation import DataValidation

from datos import EQUIPO, GANTT, INSUMOS, REVISOR, SEMANA_ACTUAL, SEMANAS, T

AZUL = "1F3A5F"
COLOR = {"hecho": "4CAF50", "atraso": "E53935", "plan": "3F51B5", "condicionado": "B0BEC5", "hito": "FFB300"}
ESTADO_TXT = {"hecho": "Hecho", "parcial": "Hecho, falta integrar", "atraso": "Atrasado", "pendiente": "Pendiente"}
ESTADO_COLOR = {"hecho": "E8F5E9", "parcial": "FFF8E1", "atraso": "FFEBEE", "pendiente": "FFFFFF"}
FASE_COLOR = {"Diagnóstico": "D7CCC8", "Desarrollo": "C5CAE9", "Validación": "B2DFDB", "Evaluación": "FFE0B2"}

fino = Side(style="thin", color="CFD8DC")
borde = Border(left=fino, right=fino, top=fino, bottom=fino)
blanco = Font(color="FFFFFF", bold=True)
ajuste = Alignment(wrap_text=True, vertical="top")
centro = Alignment(horizontal="center", vertical="center", wrap_text=True)


def relleno(c):
    return PatternFill("solid", start_color=c, end_color=c)


def titulo(ws, texto, sub, ancho):
    ws["A1"] = texto
    ws["A1"].font = Font(size=16, bold=True, color=AZUL)
    ws["A2"] = sub
    ws["A2"].font = Font(size=10, italic=True, color="546E7A")
    ws.merge_cells(start_row=1, start_column=1, end_row=1, end_column=ancho)
    ws.merge_cells(start_row=2, start_column=1, end_row=2, end_column=ancho)


def encabezado(ws, fila, textos):
    for i, x in enumerate(textos, 1):
        c = ws.cell(fila, i, x)
        c.font, c.fill, c.alignment, c.border = blanco, relleno(AZUL), centro, borde


wb = Workbook()

# ---------- Hoja 1: cronograma general ----------
ws = wb.active
ws.title = "1 Cronograma general"
titulo(ws, "Root Crew Code · Plataforma de reclutamiento multiempresa · Cronograma de 12 semanas",
       f"Reto 8 Ítaca HackTeam · Semana actual: {SEMANA_ACTUAL} (marcada con borde) · Rojo = atraso que se cierra en la semana 6",
       3 + len(SEMANAS))
encabezado(ws, 4, ["Bloque", "Responsables", "Estado"] + [f"S{n}" for n, *_ in SEMANAS])
for i, (n, fechas, fase, _) in enumerate(SEMANAS):
    c = ws.cell(5, 4 + i, fechas)
    c.alignment, c.font, c.border = centro, Font(size=8), borde
    c2 = ws.cell(6, 4 + i, fase)
    c2.alignment, c2.font, c2.fill, c2.border = centro, Font(size=8, bold=True), relleno(FASE_COLOR[fase]), borde
ws.cell(5, 1, "Fechas").font = Font(bold=True, size=9)
ws.cell(6, 1, "Fase según Ítaca").font = Font(bold=True, size=9)
fila = 7
for bloque, ini, fin, resp, est in GANTT:
    if ini is None:
        c = ws.cell(fila, 1, bloque)
        c.font, c.fill = Font(bold=True, color=AZUL), relleno("ECEFF1")
        for col in range(2, 4 + len(SEMANAS)):
            ws.cell(fila, col).fill = relleno("ECEFF1")
        fila += 1
        continue
    ws.cell(fila, 1, bloque).alignment = ajuste
    ws.cell(fila, 2, resp).alignment = ajuste
    ws.cell(fila, 3, {"hecho": "Hecho", "atraso": "Atrasado", "plan": "Planificado",
                      "condicionado": "Depende de Ítaca", "hito": "Hito"}[est]).alignment = centro
    for n in range(1, len(SEMANAS) + 1):
        c = ws.cell(fila, 3 + n)
        c.border = borde
        if ini <= n <= fin:
            c.fill = relleno(COLOR[est])
            if est == "hito":
                c.value, c.alignment, c.font = "◆", centro, Font(bold=True)
    fila += 1
# borde de la semana actual
grueso = Side(style="medium", color="E53935")
for r in range(4, fila):
    c = ws.cell(r, 3 + SEMANA_ACTUAL)
    c.border = Border(left=grueso, right=grueso, top=c.border.top, bottom=c.border.bottom)
fila += 1
ws.cell(fila, 1, "Leyenda").font = Font(bold=True)
for i, (k, txt) in enumerate([("hecho", "Hecho"), ("atraso", "Atraso de semanas 3–5"), ("plan", "Planificado"),
                              ("hito", "Hito (◆)"), ("condicionado", "Depende de insumos de Ítaca")]):
    ws.cell(fila + 1 + i, 1).fill = relleno(COLOR[k])
    ws.cell(fila + 1 + i, 2, txt)
ws.column_dimensions["A"].width = 52
ws.column_dimensions["B"].width = 26
ws.column_dimensions["C"].width = 15
for i in range(len(SEMANAS)):
    ws.column_dimensions[get_column_letter(4 + i)].width = 9
ws.freeze_panes = "D7"

# ---------- Hoja 2: detalle por semana ----------
ws = wb.create_sheet("2 Detalle por semana")
titulo(ws, "Qué se hace cada semana y a quién le toca",
       "Semanas 1–5: realizado. Semana 6 en adelante: planificado. Prioridad 1 = atraso, 2 = nuevo, 3 = si hay tiempo.", 8)
encabezado(ws, 4, ["Semana", "ID", "Responsable", "Revisa", "Tarea", "Entregable", "Estado", "Prioridad"])
fila = 5
for n, fechas, fase, nombre in SEMANAS:
    c = ws.cell(fila, 1, f"Semana {n} · {fechas} · {fase} · {nombre}")
    c.font = Font(bold=True, color="FFFFFF")
    for col in range(1, 9):
        ws.cell(fila, col).fill = relleno("C62828" if n == SEMANA_ACTUAL else "455A64")
    ws.merge_cells(start_row=fila, start_column=1, end_row=fila, end_column=8)
    fila += 1
    for x in [x for x in T if x["semana"] == n]:
        vals = [n, x["id"], x["resp"], REVISOR.get(x["resp"], "—"), x["tarea"], x["entregable"],
                ESTADO_TXT[x["estado"]], x["prioridad"]]
        for col, v in enumerate(vals, 1):
            c = ws.cell(fila, col, v)
            c.alignment, c.border = ajuste, borde
            c.fill = relleno(ESTADO_COLOR[x["estado"]])
        fila += 1
for col, w in zip("ABCDEFGH", [8, 8, 11, 9, 62, 38, 18, 9]):
    ws.column_dimensions[col].width = w
ws.freeze_panes = "A5"
ws.auto_filter.ref = f"A4:H{fila - 1}"

# ---------- Hoja 3: semana 6 ----------
ws = wb.create_sheet("3 Semana 6")
titulo(ws, "Semana 6 · 7 al 13 de diciembre · ESTAMOS ATRASADOS",
       "Las semanas 3 a 5 se entregaron el 3–5 de diciembre y el backend y la app aún no están conectados. "
       "Primero se cierra el atraso (prioridad 1) y luego se avanza lo nuevo (prioridad 2). Entrega: viernes 11 dic, 8:00 p. m.", 9)
encabezado(ws, 4, ["ID", "Prioridad", "Tarea", "Cómo", "Por qué", "Responsable", "Revisa", "Entregable", "¿Hecho?"])
dv = DataValidation(type="list", formula1='"Sí,No,En curso"', allow_blank=True)
ws.add_data_validation(dv)
fila = 5
for titulo_g, pr, color in [("A. ATRASO DE LAS SEMANAS 3 A 5 (se hace primero)", 1, "C62828"),
                            ("B. LO NUEVO DE LA SEMANA 6 · Solicitud de personal y convocatoria", 2, "3F51B5")]:
    c = ws.cell(fila, 1, titulo_g)
    c.font = Font(bold=True, color="FFFFFF")
    for col in range(1, 10):
        ws.cell(fila, col).fill = relleno(color)
    ws.merge_cells(start_row=fila, start_column=1, end_row=fila, end_column=9)
    fila += 1
    for x in [x for x in T if x["semana"] == 6 and x["prioridad"] == pr]:
        vals = [x["id"], pr, x["tarea"], x["como"], x["porque"], x["resp"], REVISOR.get(x["resp"], "—"),
                x["entregable"], "No"]
        for col, v in enumerate(vals, 1):
            c = ws.cell(fila, col, v)
            c.alignment, c.border = ajuste, borde
        dv.add(ws.cell(fila, 9))
        fila += 1
fila += 1
ws.cell(fila, 1, "Carga por persona").font = Font(bold=True, color=AZUL)
fila += 1
for p in EQUIPO:
    ids = [x["id"] for x in T if x["semana"] == 6 and x["resp"] == p]
    ws.cell(fila, 1, p).font = Font(bold=True)
    ws.cell(fila, 3, ", ".join(ids))
    ws.cell(fila, 4, EQUIPO[p])
    fila += 1
for col, w in zip("ABCDEFGHI", [8, 9, 38, 60, 44, 11, 9, 30, 10]):
    ws.column_dimensions[col].width = w
ws.freeze_panes = "A5"

# ---------- Hoja 4: hitos e insumos ----------
ws = wb.create_sheet("4 Insumos de Ítaca")
titulo(ws, "Insumos que necesitamos de Ítaca y para qué semana", "Sin estos insumos, la tarea de esa semana se hace con datos de ejemplo.", 3)
encabezado(ws, 4, ["Insumo", "Se necesita en", "Estado"])
for i, (ins, sem, est) in enumerate(INSUMOS, 5):
    for col, v in enumerate([ins, f"Semana {sem}", est], 1):
        c = ws.cell(i, col, v)
        c.alignment, c.border = ajuste, borde
ws.column_dimensions["A"].width = 70
ws.column_dimensions["B"].width = 16
ws.column_dimensions["C"].width = 14

for hoja in wb.worksheets:
    hoja.sheet_view.showGridLines = False
    hoja.page_setup.orientation = "landscape"
    hoja.page_setup.fitToWidth = 1
    hoja.page_setup.fitToHeight = 0
    hoja.sheet_properties.pageSetUpPr.fitToPage = True

if __name__ == "__main__":
    import sys
    salida = sys.argv[1]
    wb.save(salida)
    print("Gantt:", salida)
