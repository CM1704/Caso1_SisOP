"""
Aplicacion web 'Hola Mundo' para el Analisis de Caso #1 - BISOF-18.

Cada instancia muestra su hostname (ID del contenedor) y un color derivado
de ese hostname, de modo que el balanceo de carga de HAProxy sea visible
a simple vista: al refrescar, cambia el color y el nombre del contenedor.
"""

import datetime
import os
import socket
import sys

from flask import Flask, jsonify, make_response

app = Flask(__name__)

HOSTNAME = socket.gethostname()
INSTANCIA = os.environ.get("INSTANCIA", HOSTNAME)


def obtener_ip() -> str:
    try:
        return socket.gethostbyname(HOSTNAME)
    except socket.gaierror:
        return "desconocida"


# Color estable derivado del hostname: cada contenedor tiene su propio tono.
HUE = sum(ord(c) for c in HOSTNAME) % 360

PLANTILLA = """<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <meta http-equiv="refresh" content="5">
  <title>Hola Mundo - __INSTANCIA__</title>
  <style>
    :root {
      --tono: __HUE__;
    }
    * { margin: 0; padding: 0; box-sizing: border-box; }
    body {
      min-height: 100vh;
      display: flex;
      align-items: center;
      justify-content: center;
      font-family: "Segoe UI", system-ui, sans-serif;
      background: linear-gradient(135deg,
        hsl(var(--tono), 65%, 22%) 0%,
        hsl(var(--tono), 70%, 40%) 100%);
      color: #fff;
    }
    .tarjeta {
      text-align: center;
      background: rgba(255, 255, 255, 0.08);
      border: 1px solid rgba(255, 255, 255, 0.25);
      border-radius: 16px;
      padding: 3rem 4rem;
      backdrop-filter: blur(6px);
      box-shadow: 0 20px 60px rgba(0, 0, 0, 0.35);
    }
    h1 { font-size: 3rem; letter-spacing: -1px; }
    .subtitulo { opacity: 0.85; margin-top: 0.5rem; font-size: 1.05rem; }
    .datos {
      margin-top: 2rem;
      display: grid;
      gap: 0.6rem;
      font-family: "Consolas", monospace;
      font-size: 0.95rem;
      text-align: left;
    }
    .datos span { opacity: 0.7; }
    .insignia {
      display: inline-block;
      margin-top: 1.8rem;
      background: hsl(var(--tono), 80%, 30%);
      border: 1px solid rgba(255,255,255,0.4);
      padding: 0.55rem 1.4rem;
      border-radius: 999px;
      font-weight: 600;
      font-size: 1.1rem;
    }
    .nota { margin-top: 1.6rem; font-size: 0.8rem; opacity: 0.6; }
  </style>
</head>
<body>
  <main class="tarjeta">
    <h1>&iexcl;Hola, Mundo! &#128051;</h1>
    <p class="subtitulo">Plataforma Web Institucional Escalable &mdash; BISOF-18</p>
    <div class="insignia">Atendido por: __INSTANCIA__</div>
    <div class="datos">
      <div><span>Contenedor (hostname):</span> __HOSTNAME__</div>
      <div><span>IP interna:</span> __IP__</div>
      <div><span>Hora del servidor:</span> __HORA__</div>
      <div><span>Python:</span> __PYTHON__</div>
    </div>
    <p class="nota">La p&aacute;gina se refresca cada 5 s: observe c&oacute;mo HAProxy
    alterna entre instancias (cambia el color y el nombre).</p>
  </main>
</body>
</html>
"""


@app.route("/")
def hola_mundo():
    html = (
        PLANTILLA
        .replace("__INSTANCIA__", INSTANCIA)
        .replace("__HOSTNAME__", HOSTNAME)
        .replace("__IP__", obtener_ip())
        .replace("__HORA__", datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S"))
        .replace("__PYTHON__", sys.version.split()[0])
        .replace("__HUE__", str(HUE))
    )
    respuesta = make_response(html)
    # Encabezado util para verificar el balanceo con: curl -skI https://localhost/
    respuesta.headers["X-Servidor"] = INSTANCIA
    return respuesta


@app.route("/health")
def health():
    """Endpoint usado por HAProxy (option httpchk) para los health checks."""
    return jsonify(estado="ok", servidor=INSTANCIA, hostname=HOSTNAME)


if __name__ == "__main__":
    # Solo para desarrollo local sin Docker. En el contenedor se usa Gunicorn.
    app.run(host="0.0.0.0", port=8080)
