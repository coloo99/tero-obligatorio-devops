"""Lambda tero-alert-notifier.

Recibe dos tipos de evento y publica un aviso claro, en español, en el topic
tero-notificaciones:

- Alarmas de CloudWatch, que llegan por el topic de SNS tero-alertas.
- Escaneos de imágenes de ECR terminados, que llegan por la regla de EventBridge
  tero-ecr-escaneo. Solo avisa si el escaneo encontró algo CRITICAL o HIGH.

Variables de entorno:
- TOPIC_ARN: topic donde se publica el aviso (tero-notificaciones).
- REPO_URL: repositorio de GitHub, para armar el link al runbook de cada alarma.
- MODO_PRUEBA=1: arma el aviso y lo muestra en lugar de publicarlo (prueba local, sin AWS).

No tiene dependencias: boto3 ya viene en el runtime de Python de Lambda y solo se
importa cuando hay que publicar de verdad.
"""

import json
import os
import re
import unicodedata
from datetime import datetime, timedelta, timezone

# Uruguay no tiene horario de verano desde 2015: siempre UTC-3. Se usa un huso fijo
# porque zoneinfo necesita la base de husos horarios, que no siempre está en Windows.
HORA_URUGUAY = timezone(timedelta(hours=-3), "UYT")

ESTADOS = {
    "ALARM": "ALARMA",
    "OK": "OK",
    "INSUFFICIENT_DATA": "SIN DATOS",
}

QUE_SIGNIFICA = {
    "ALARMA": "La métrica superó el umbral de la alarma. Hay que revisar el servicio siguiendo el runbook.",
    "RESUELTO": "La métrica volvió a estar dentro del umbral. No hace falta hacer nada más que anotarlo.",
    "OK": "La alarma está dentro del umbral.",
    "SIN DATOS": "CloudWatch no tiene datos suficientes para evaluar la alarma (por ejemplo, el ambiente está apagado).",
}

SEVERIDADES_QUE_AVISAN = ("CRITICAL", "HIGH")


def handler(event, context=None):
    """Punto de entrada de la Lambda."""
    if "Records" in event:
        avisos = [aviso_de_alarma(r) for r in event["Records"] if r.get("EventSource") == "aws:sns"]
        for asunto, texto in avisos:
            publicar(asunto, texto)
        print(json.dumps({"tipo": "alarma", "avisos": len(avisos)}))
        return {"notificado": len(avisos) > 0, "avisos": len(avisos)}

    if event.get("source") == "aws.ecr" and event.get("detail-type") == "ECR Image Scan":
        aviso = aviso_de_escaneo(event)
        if aviso is None:
            print(json.dumps({"tipo": "escaneo", "notificado": False, "repositorio": event["detail"].get("repository-name")}))
            return {"notificado": False, "motivo": "Sin hallazgos CRITICAL ni HIGH"}
        publicar(*aviso)
        print(json.dumps({"tipo": "escaneo", "notificado": True, "repositorio": event["detail"].get("repository-name")}))
        return {"notificado": True}

    print(json.dumps({"tipo": "desconocido", "claves": sorted(event.keys())}))
    return {"notificado": False, "motivo": "Evento no reconocido"}


def aviso_de_alarma(registro):
    """Arma el asunto y el texto del aviso de una alarma de CloudWatch."""
    alarma = json.loads(registro["Sns"]["Message"])
    nombre = alarma["AlarmName"]
    nuevo = ESTADOS.get(alarma["NewStateValue"], alarma["NewStateValue"])
    anterior = ESTADOS.get(alarma.get("OldStateValue", ""), alarma.get("OldStateValue", ""))
    if nuevo == "OK" and anterior == "ALARMA":
        nuevo = "RESUELTO"

    ambiente = ambiente_de(nombre)
    region = region_actual()
    descripcion = alarma.get("AlarmDescription") or ""
    runbook = runbook_de(descripcion)

    lineas = [
        f"Estado: {nuevo} (antes: {anterior or 'sin estado'})",
        f"Alarma: {nombre}",
        f"Ambiente: {ambiente}",
        f"Hora: {hora_uruguay(alarma.get('StateChangeTime'))} (hora de Uruguay)",
        "",
        f"Qué significa: {QUE_SIGNIFICA.get(nuevo, '')}",
        f"Qué mide: {descripcion.split(' Runbook:')[0] or 'sin descripción'}",
        f"Motivo de CloudWatch: {alarma.get('NewStateReason', '')}",
        "",
        f"Dashboard: https://{region}.console.aws.amazon.com/cloudwatch/home?region={region}#dashboards/dashboard/tero-{ambiente}",
        f"Alarma en la consola: https://{region}.console.aws.amazon.com/cloudwatch/home?region={region}#alarmsV2:alarm/{nombre}",
    ]
    if runbook:
        lineas.append(f"Runbook: {runbook}")

    asunto = f"Tero {ambiente}: {nuevo} {nombre}"
    return solo_ascii(asunto), "\n".join(lineas)


def aviso_de_escaneo(evento):
    """Arma el aviso de un escaneo de ECR, o devuelve None si no hay nada grave."""
    detalle = evento["detail"]
    conteo = detalle.get("finding-severity-counts") or {}
    graves = {s: conteo.get(s, 0) for s in SEVERIDADES_QUE_AVISAN}
    if detalle.get("scan-status") != "COMPLETE" or sum(graves.values()) == 0:
        return None

    repositorio = detalle["repository-name"]
    tags = detalle.get("image-tags") or ["(sin tag)"]
    digest = detalle.get("image-digest", "")
    region = evento.get("region") or region_actual()
    cuenta = evento.get("account", "")
    otras = ", ".join(f"{s}: {n}" for s, n in sorted(conteo.items()) if s not in SEVERIDADES_QUE_AVISAN)

    lineas = [
        f"Repositorio: {repositorio}",
        f"Tag: {', '.join(tags)}",
        f"Imagen: {digest}",
        f"Hora del escaneo: {hora_uruguay(evento.get('time'))} (hora de Uruguay)",
        "",
        f"CRITICAL: {graves['CRITICAL']}",
        f"HIGH: {graves['HIGH']}",
    ]
    if otras:
        lineas.append(f"Otras severidades: {otras}")
    lineas += [
        "",
        "Qué significa: el escaneo de ECR encontró vulnerabilidades graves en una imagen publicada. "
        "Hay que revisar si la imagen está desplegada, actualizar la dependencia o la imagen base "
        "y publicar una versión nueva por el pipeline.",
        "",
        f"Imágenes del repositorio: https://{region}.console.aws.amazon.com/ecr/repositories/private/{cuenta}/{repositorio}?region={region}",
        "Detalle de los hallazgos desde la terminal:",
        f"  aws ecr describe-image-scan-findings --repository-name {repositorio} --image-id imageDigest={digest}",
    ]

    asunto = f"Tero: hallazgo de seguridad en {repositorio}:{tags[0]} ({graves['CRITICAL']} CRITICAL, {graves['HIGH']} HIGH)"
    return solo_ascii(asunto), "\n".join(lineas)


def publicar(asunto, texto):
    """Publica el aviso en el topic, o lo muestra si está en modo prueba."""
    if os.environ.get("MODO_PRUEBA") == "1":
        print(f"--- Asunto: {asunto}")
        print(texto)
        print("---")
        return
    import boto3  # viene en el runtime de Lambda; no hace falta en la prueba local

    boto3.client("sns").publish(TopicArn=os.environ["TOPIC_ARN"], Subject=asunto, Message=texto)


def ambiente_de(nombre_alarma):
    """tero-dev-latencia-alta -> dev."""
    partes = nombre_alarma.split("-")
    return partes[1] if len(partes) > 2 and partes[0] == "tero" else "desconocido"


def runbook_de(descripcion):
    """Saca la ruta del runbook de la descripción de la alarma y arma el link a GitHub."""
    encontrado = re.search(r"Runbook:\s*(\S+\.md)", descripcion)
    if not encontrado:
        return ""
    repo = os.environ.get("REPO_URL", "").rstrip("/")
    ruta = encontrado.group(1)
    return f"{repo}/blob/main/{ruta}" if repo else ruta


def region_actual():
    return os.environ.get("AWS_REGION", "us-east-1")


def hora_uruguay(texto):
    """Convierte la hora de AWS (UTC) a hora de Uruguay. Si no la entiende, la deja igual."""
    if not texto:
        return "sin hora"
    normal = re.sub(r"\.\d+", "", texto).replace("Z", "+00:00")
    normal = re.sub(r"([+-]\d{2})(\d{2})$", r"\1:\2", normal)
    try:
        return datetime.fromisoformat(normal).astimezone(HORA_URUGUAY).strftime("%d/%m/%Y %H:%M:%S")
    except ValueError:
        return texto


def solo_ascii(texto):
    """SNS solo acepta asuntos en ASCII y de menos de 100 caracteres."""
    sin_tildes = unicodedata.normalize("NFKD", texto).encode("ascii", "ignore").decode("ascii")
    return sin_tildes[:99]
