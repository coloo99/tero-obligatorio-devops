"""Prueba local de la Lambda, sin AWS.

Uso (desde src/alert-notifier):
    MODO_PRUEBA=1 python probar.py eventos/alarma.json
    MODO_PRUEBA=1 python probar.py eventos/ecr-hallazgo.json

Con MODO_PRUEBA=1 la Lambda muestra el asunto y el texto del aviso en lugar de publicarlo.
Solo se aceptan los eventos de la carpeta eventos/: el archivo que se abre sale de esa
lista, no del argumento, así que no se puede leer otro archivo del disco.
"""

import json
import os
import sys
from pathlib import Path

import notifier

# Git Bash muestra UTF-8: sin esto, en Windows las tildes salen mal.
sys.stdout.reconfigure(encoding="utf-8")

if len(sys.argv) != 2:
    sys.exit("Uso: MODO_PRUEBA=1 python probar.py <evento.json>")

if os.environ.get("MODO_PRUEBA") != "1":
    sys.exit("Falta MODO_PRUEBA=1: sin eso la Lambda intentaría publicar en SNS.")

os.environ.setdefault("REPO_URL", "https://github.com/coloo99/tero-obligatorio-devops")

CARPETA_EVENTOS = Path(__file__).resolve().parent / "eventos"
disponibles = {ruta.name: ruta for ruta in CARPETA_EVENTOS.glob("*.json")}

pedido = Path(sys.argv[1]).name
if pedido not in disponibles:
    sys.exit(f"Evento desconocido: {pedido}. Disponibles: {', '.join(sorted(disponibles))}")

evento = json.loads(disponibles[pedido].read_text(encoding="utf-8"))

print(json.dumps(notifier.handler(evento), ensure_ascii=False))
