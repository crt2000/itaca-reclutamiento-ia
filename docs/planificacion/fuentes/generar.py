"""Genera los PDF y el Excel de docs/planificacion.

Uso (desde esta carpeta):  python generar.py
Necesita: Google Chrome o Microsoft Edge instalado, internet (dibuja los diagramas con Mermaid)
y openpyxl (pip install openpyxl) para el Excel.
"""
import html
import os
import re
import subprocess
import sys
from pathlib import Path

from datos import EQUIPO, GANTT, INSUMOS, REVISOR, SEMANA_ACTUAL, SEMANAS, T

AQUI = Path(__file__).resolve().parent
SALIDA = AQUI.parent
FECHA = "6 de diciembre de 2026"
NAVEGADORES = [
    r"C:\Program Files\Google\Chrome\Application\chrome.exe",
    r"C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe",
]

e = html.escape
ESTADO_TXT = {"hecho": "Hecho", "parcial": "Falta integrar", "atraso": "Atrasado", "pendiente": "Pendiente"}
PRIORIDAD_TXT = {1: "Atraso · primero", 2: "Nuevo", 3: "Si hay tiempo"}
QUIEN_REVISA = {v: k for k, v in REVISOR.items()}  # a quién revisa cada uno


def escapar_mermaid(m):
    # "<<interfaz>>" se leería como etiqueta HTML; Mermaid decodifica las entidades al dibujar.
    return m.group(1) + m.group(2).replace("<<", "&lt;&lt;").replace(">>", "&gt;&gt;") + m.group(3)


def plantilla(titulo, cuerpo):
    cuerpo = cuerpo.replace("{{FECHA}}", FECHA).replace("{{SEMANA}}", str(SEMANA_ACTUAL))
    cuerpo = re.sub(r'(<pre class="mermaid">)(.*?)(</pre>)', escapar_mermaid, cuerpo, flags=re.S)
    css = (AQUI / "estilo.css").read_text(encoding="utf-8")
    return f"""<!DOCTYPE html><html lang="es"><head><meta charset="utf-8"><title>{e(titulo)}</title>
<style>{css}</style>
<script src="https://cdn.jsdelivr.net/npm/mermaid@11/dist/mermaid.min.js"></script></head>
<body>{cuerpo}
<script>
mermaid.initialize({{startOnLoad:false, theme:'neutral', securityLevel:'loose',
  fontFamily:'Segoe UI, Arial, sans-serif', flowchart:{{htmlLabels:true, useMaxWidth:true}},
  sequence:{{useMaxWidth:true, mirrorActors:false, messageMargin:26, boxMargin:6}}, class:{{useMaxWidth:true}}}});
mermaid.run().then(()=>{{document.title='LISTO'}}).catch(e=>{{document.body.insertAdjacentHTML('afterbegin','<p style="color:red">ERROR MERMAID: '+e+'</p>')}});
</script></body></html>"""


# ---------- piezas generadas desde datos.py ----------
def tabla_gantt():
    cab = "".join(f'<th{" class=hoy" if n == SEMANA_ACTUAL else ""}>S{n}<br><span style="font-weight:400">{f}</span></th>'
                  for n, f, *_ in SEMANAS)
    filas = [f'<tr><td></td>{"".join(f"<td><i>{fase}</i></td>" for _, _, fase, _ in SEMANAS)}<td></td></tr>']
    for bloque, ini, fin, resp, est in GANTT:
        if ini is None:
            filas.append(f'<tr class="grupo"><td colspan="{len(SEMANAS) + 2}">{e(bloque)}</td></tr>')
            continue
        celdas = ""
        for n, *_ in SEMANAS:
            clase = f"b-{est}" if ini <= n <= fin else ""
            hoy = " hoy" if n == SEMANA_ACTUAL else ""
            marca = "◆" if est == "hito" and ini <= n <= fin else ""
            celdas += f'<td class="{clase}{hoy}">{marca}</td>'
        filas.append(f"<tr><td>{e(bloque)}</td>{celdas}<td style='text-align:left'>{e(resp)}</td></tr>")
    muestras = [("b-hecho", "Hecho"), ("b-atraso", "Atraso"), ("b-plan", "Planificado"), ("b-hito", "Hito (◆)"),
                ("b-condicionado", "Depende de Ítaca"), ("hoy", "Semana actual")]
    leyenda = ('<p class="leyenda">'
               + "".join(f'<span><i class="{c}"></i>{t}</span>' for c, t in muestras) + "</p>")
    return (f'<table class="gantt"><tr><th style="width:30%">Bloque</th>{cab}<th style="width:15%">Responsables</th></tr>'
            f'{"".join(filas)}</table>{leyenda}')


def tabla_semana6():
    out = []
    for titulo, pr in [("A. Atraso de las semanas 3 a 5 (se hace primero)", 1),
                       ("B. Lo nuevo de la semana 6: solicitud de personal y convocatoria", 2)]:
        out.append(f"<h2>{titulo}</h2><table><tr><th style='width:8%'>ID</th><th>Tarea</th><th style='width:10%'>Responsable</th>"
                   "<th style='width:9%'>Revisa</th><th style='width:27%'>Entregable</th></tr>")
        for x in [x for x in T if x["semana"] == 6 and x["prioridad"] == pr]:
            out.append(f"<tr><td>{x['id']}</td><td>{e(x['tarea'])}</td><td>{x['resp']}</td>"
                       f"<td>{REVISOR.get(x['resp'], '—')}</td><td>{e(x['entregable'])}</td></tr>")
        out.append("</table>")
    out.append("<p><b>Entrega:</b> viernes 11 de diciembre, 8:00 p. m. Si una tarea nueva no se termina, pasa a la semana 7; "
               "una tarea de atraso no puede pasar.</p>")
    return "".join(out)


def tabla_insumos():
    filas = "".join(f"<tr><td>{e(i)}</td><td>Semana {s}</td><td>{e(est)}</td></tr>" for i, s, est in INSUMOS)
    return f"<table><tr><th>Insumo</th><th style='width:16%'>Se necesita en</th><th style='width:14%'>Estado</th></tr>{filas}</table>"


# ---------- guía por desarrollador ----------
def guia():
    p = [f"""<section class="portada">
  <div class="eq">Root Crew Code · Reto 8 · ItacaHackTeam</div>
  <h1>Guía por desarrollador<br>Semanas {SEMANA_ACTUAL} a 12</h1>
  <div class="sub">Qué hace cada integrante, cómo hacerlo y por qué. Cada viernes se envía la lista de verificación de la semana con lo hecho y entregado.</div>
  <div class="meta">{{{{FECHA}}}} · Semana {{{{SEMANA}}}} de 12<br>Diego · Dandy · Isabel · Dayana · Edu</div>
</section>
<h1>Cómo usar esta guía</h1>
<ol>
<li>Busca tu sección. Cada semana tiene tus tareas en orden de prioridad: <span class="etq p1">Atraso · primero</span> <span class="etq p2">Nuevo</span> <span class="etq p3">Si hay tiempo</span>.</li>
<li>Lee el <b>cómo</b> antes de empezar y el <b>por qué</b> si dudas de qué es lo importante.</li>
<li>Trabaja en una rama <code>feature/…</code> y abre un Pull Request a <code>develop</code>. Tu revisor está indicado en tu sección.</li>
<li><b>Cada viernes antes de las 8:00 p. m.</b> envía al grupo tu lista de verificación marcada (✔ hecho, ✘ no hecho con el motivo) con los enlaces y evidencias.</li>
<li>Si algo te bloquea, avísalo <b>el mismo día</b>, no el viernes.</li>
</ol>

<h2>Situación actual</h2>
<div class="alerta"><b>Estamos atrasados.</b> Lo de las semanas 3 a 5 se entregó entre el 3 y el 5 de diciembre y la app todavía no usa el backend real. En la semana 6 primero se cierra ese atraso. Una tarea de atraso no puede pasar a la semana siguiente.</div>

<h2>"Terminado" significa</h2>
<table class="check">
<tr><td>☐</td><td>Funciona contra la API real (no solo con datos de ejemplo).</td></tr>
<tr><td>☐</td><td>Tiene pruebas automáticas y pasan: <code>pytest</code> en backend, <code>flutter analyze</code> y <code>flutter test</code> en frontend.</td></tr>
<tr><td>☐</td><td>Frontend: se ve bien en escritorio y en celular (360 px). Backend: documentado en Swagger con ejemplo.</td></tr>
<tr><td>☐</td><td>Respeta las reglas de negocio (cita el código RN-… en el PR) y la matriz de permisos.</td></tr>
<tr><td>☐</td><td>Revisado y aprobado por tu revisor, y fusionado en <code>develop</code>.</td></tr>
<tr><td>☐</td><td>Sin contraseñas, llaves ni datos personales reales en el repositorio.</td></tr>
</table>

<h2>Flujo de Git (cada tarea)</h2>
<table>
<tr><th style="width:40%">Paso</th><th>Comando</th></tr>
<tr><td>1. Actualizar y crear tu rama desde develop</td><td><code>git switch develop; git pull; git switch -c feature/recruitment-solicitud</code></td></tr>
<tr><td>2. Guardar avances (commits pequeños)</td><td><code>git add &lt;archivos&gt;; git commit -m "S6-N3: formulario de solicitud"</code></td></tr>
<tr><td>3. Subir y abrir el Pull Request a develop</td><td><code>git push -u origin feature/recruitment-solicitud</code> y en GitHub: Compare &amp; pull request (base: develop)</td></tr>
<tr><td>4. Antes de fusionar, traer lo nuevo de develop</td><td><code>git pull origin develop</code> y vuelve a correr las pruebas</td></tr>
</table>
<p>Por qué: <code>main</code> está protegida y <code>develop</code> recibe el trabajo de todos. Ramas cortas y PR pequeños se revisan rápido y chocan menos.</p>

<h2>Contrato primero</h2>
<p>Antes de programar un endpoint nuevo, el backend publica en <code>docs/</code> el JSON de ejemplo de la petición y la respuesta. Así el frontend trabaja con datos de ejemplo el mismo día y no espera a que el backend termine.</p>

<h2>Mensaje semanal (copiar y completar)</h2>
<div class="nota" style="font-family:Consolas,monospace;font-size:9pt;white-space:pre-line">Entrega semana N – [Nombre]
Rama / PR: [enlace]
✔ [ID] [tarea] – evidencia: [enlace o adjunto]
✔ [ID] [tarea] – …
✘ [ID] [tarea] – motivo: … – nueva fecha: …
Revisé el PR de: [nombre] [enlace]
Bloqueos o insumos que necesito: …
Pendiente para la próxima semana: …</div>

<h2>Quién revisa a quién</h2>
<table><tr><th>Integrante</th><th>Su trabajo lo revisa</th><th>Revisa el trabajo de</th></tr>
{"".join(f"<tr><td><b>{n}</b></td><td>{REVISOR[n]}</td><td>{QUIEN_REVISA[n]}</td></tr>" for n in EQUIPO)}</table>
"""]
    for persona, rol in EQUIPO.items():
        mias = lambda x: x["resp"] in (persona, "Todos")
        p.append(f'<h1 class="salto">{persona}</h1><p><b>{e(rol)}</b><br>Tu trabajo lo revisa <b>{REVISOR[persona]}</b>. '
                 f'Tú revisas a <b>{QUIEN_REVISA[persona]}</b>.</p>')
        pasadas = [x for x in T if x["semana"] < SEMANA_ACTUAL and mias(x)]
        if pasadas:
            p.append("<h2>Lo que ya entregaste (semanas 1 a 5)</h2><ul>")
            for x in pasadas:
                p.append(f"<li>S{x['semana']}: {e(x['tarea'])} <span class='etq e-{x['estado']}'>{ESTADO_TXT[x['estado']]}</span></li>")
            p.append("</ul>")
        for n, fechas, fase, nombre in SEMANAS:
            if n < SEMANA_ACTUAL:
                continue
            tareas = sorted([x for x in T if x["semana"] == n and mias(x)], key=lambda x: x["prioridad"])
            if not tareas:
                continue
            p.append(f'<h2>Semana {n} · {fechas}</h2><p style="color:#546E7A">{e(nombre)} · Fase de Ítaca: {fase}</p>')
            for x in tareas:
                partes = [f'<div class="tarea"><div class="cab">{x["id"]} · {e(x["tarea"])} '
                          f'<span class="etq p{x["prioridad"]}">{PRIORIDAD_TXT[x["prioridad"]]}</span></div>']
                if x["como"]:
                    partes.append(f'<div><span class="k">Cómo:</span> {e(x["como"])}</div>')
                if x["porque"]:
                    partes.append(f'<div><span class="k">Por qué:</span> {e(x["porque"])}</div>')
                if x["entregable"]:
                    partes.append(f'<div><span class="k">Entregas:</span> {e(x["entregable"])}</div>')
                partes.append("</div>")
                p.append("".join(partes))
            fijo = [f"PR a develop revisado y aprobado por {REVISOR[persona]}",
                    "Pruebas automáticas y análisis en verde",
                    "Probado en escritorio y celular" if persona in ("Isabel", "Dayana", "Edu")
                    else "Endpoints documentados en Swagger con ejemplo",
                    "Evidencia adjunta (capturas o video)",
                    f"Revisé el PR de {QUIEN_REVISA[persona]}",
                    "Avisé bloqueos e insumos faltantes antes del viernes"]
            filas = "".join(f"<tr><td>☐</td><td>{x['id']} · {e(x['tarea'])}</td></tr>" for x in tareas)
            filas += "".join(f"<tr><td>☐</td><td>{e(f)}</td></tr>" for f in fijo)
            p.append(f'<div style="page-break-inside:avoid"><h3>Lista de verificación · semana {n} '
                     f'(enviar el viernes antes de las 8:00 p. m.)</h3><table class="check">{filas}</table></div>')
    return "".join(p)


DOCUMENTOS = [
    ("01_Plan_de_Accion_v2", "Plan de acción v2", lambda: (AQUI / "01_plan.html").read_text(encoding="utf-8")
     .replace("{{GANTT}}", tabla_gantt()).replace("{{SEMANA6}}", tabla_semana6()).replace("{{INSUMOS}}", tabla_insumos())),
    ("02_Guia_por_desarrollador", "Guía por desarrollador", guia),
    ("03_Diagramas_de_clases", "Diagramas de clases", lambda: (AQUI / "03_clases.html").read_text(encoding="utf-8")),
    ("04_Diagramas_UML", "Diagramas UML", lambda: (AQUI / "04_uml.html").read_text(encoding="utf-8")),
    ("05_Gestion_de_procesos", "Gestión de procesos", lambda: (AQUI / "05_procesos.html").read_text(encoding="utf-8")),
    ("06_Reglas_de_negocio", "Reglas de negocio", lambda: (AQUI / "06_reglas.html").read_text(encoding="utf-8")),
]


def imprimir(html_path, pdf_path):
    nav = next((n for n in NAVEGADORES if os.path.exists(n)), None)
    if not nav:
        sys.exit("No encontré Chrome ni Edge.")
    subprocess.run([nav, "--headless=new", "--disable-gpu", "--no-pdf-header-footer",
                    "--virtual-time-budget=30000", f"--print-to-pdf={pdf_path}", html_path.as_uri()],
                   check=True, capture_output=True)


if __name__ == "__main__":
    solo = sys.argv[1:]
    tmp = AQUI / "_html"
    tmp.mkdir(exist_ok=True)
    for nombre, titulo, cuerpo in DOCUMENTOS:
        if solo and not any(s in nombre for s in solo):
            continue
        h = tmp / f"{nombre}.html"
        h.write_text(plantilla(titulo, cuerpo()), encoding="utf-8")
        imprimir(h, SALIDA / f"{nombre}.pdf")
        print("PDF:", nombre)
    if not solo:
        subprocess.run([sys.executable, str(AQUI / "gantt.py"), str(SALIDA / "00_Gantt_RootCrewCode_12_semanas.xlsx")],
                       check=True, cwd=AQUI)
