"""Prueba local de la Lambda, sin AWS.

Uso (desde src/alert-notifier):
    MODO_PRUEBA=1 python probar.py eventos/alarma.json
    MODO_PRUEBA=1 python probar.py eventos/ecr-hallazgo.json

Con MODO_PRUEBA=1 la Lambda muestra el asunto y el texto del aviso en lugar de publicarlo.
"""

import json
import os
import sys

import notifier

# Git Bash muestra UTF-8: sin esto, en Windows las tildes salen mal.
sys.stdout.reconfigure(encoding="utf-8")

if len(sys.argv) != 2:
    sys.exit("Uso: MODO_PRUEBA=1 python probar.py <evento.json>")

if os.environ.get("MODO_PRUEBA") != "1":
    sys.exit("Falta MODO_PRUEBA=1: sin eso la Lambda intentaría publicar en SNS.")

os.environ.setdefault("REPO_URL", "https://github.com/coloo99/tero-obligatorio-devops")

with open(sys.argv[1], encoding="utf-8") as archivo:
    evento = json.load(archivo)

print(json.dumps(notifier.handler(evento), ensure_ascii=False))
