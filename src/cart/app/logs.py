"""Logs en JSON, una línea por evento, con los mismos campos en los 6 servicios de Tero:
time, level (info, warn o error), service y msg. Las líneas de los pedidos HTTP agregan
method, path, status y duration_ms. Así una sola consulta de CloudWatch Logs Insights
busca en todos los servicios a la vez.
"""

import json
import logging
import sys
from datetime import datetime, timezone

SERVICIO = "carts"

_NIVELES = {
    logging.DEBUG: "debug",
    logging.INFO: "info",
    logging.WARNING: "warn",
    logging.ERROR: "error",
    logging.CRITICAL: "error",
}


class FormatoJson(logging.Formatter):
    def format(self, record: logging.LogRecord) -> str:
        datos = {
            "time": datetime.fromtimestamp(record.created, timezone.utc).isoformat(timespec="milliseconds"),
            "level": _NIVELES.get(record.levelno, "info"),
            "service": SERVICIO,
            "msg": record.getMessage(),
        }
        datos.update(getattr(record, "campos", {}))
        if record.exc_info:
            datos["stack"] = self.formatException(record.exc_info)
        return json.dumps(datos, ensure_ascii=False)


def configurar() -> logging.Logger:
    """Pone el formato JSON en la raíz y en los loggers de uvicorn.

    Se llama al importar la app, después de que uvicorn configuró sus logs, así que
    reemplaza sus handlers de texto. El log de accesos de uvicorn se apaga con
    --no-access-log (Dockerfile): los pedidos los registra el middleware de main.py,
    que además mide la duración.
    """
    handler = logging.StreamHandler(sys.stdout)
    handler.setFormatter(FormatoJson())
    for nombre in ("", "uvicorn", "uvicorn.error"):
        logger = logging.getLogger(nombre)
        logger.handlers = [handler]
        logger.setLevel(logging.INFO)
        logger.propagate = nombre == ""
    return logging.getLogger("carts")
