# ADR-0015: Una Lambda convierte las alarmas y los escaneos de ECR en avisos claros

Fecha: 03/12/2026 · Estado: Aceptada

## Contexto

El mail que manda CloudWatch está en inglés, con la hora en UTC, y no dice qué hacer. Los escaneos de ECR (ADR-0011) dejan sus hallazgos en la consola, donde nadie los mira si no los busca.

## Decisión

- **Una Lambda en Python (`tero-alert-notifier`)** recibe las alarmas (suscripta a `tero-alertas`) y los escaneos de ECR (regla de EventBridge `tero-ecr-escaneo`, evento "ECR Image Scan" de los 6 repositorios). Manda un aviso con el estado, la hora de Uruguay, qué significa, qué mide y los links al dashboard, a la alarma y al runbook; cuando la alarma vuelve a OK, avisa "RESUELTO". De los escaneos, avisa solo si hay hallazgos CRITICAL o HIGH.
- **Publica en un topic aparte, `tero-notificaciones`.**
- **Va en `infra/shared`,** una para los tres ambientes: saca el ambiente del nombre de la alarma (`tero-dev-...`).
- **Prueba local sin AWS:** `probar.py` con `MODO_PRUEBA=1` y los eventos de `eventos/`. El script solo abre los archivos de esa carpeta (SonarCloud lo marcó como path traversal en el PR #55 y se corrigió).

## Alternativas consideradas

- **Quedarse con el mail crudo de CloudWatch:** es el problema que se quiere resolver.
- **AWS Chatbot o un servicio externo de alertas:** otra herramienta y otra cuenta para lo mismo.
- **Publicar en el mismo `tero-alertas`:** la Lambda se volvería a invocar con su propio aviso, sin fin.
- **Un notificador por ambiente en `infra/envs`:** tres copias iguales, y la suscripción habría que confirmarla cada día.
- **Revisar los hallazgos de ECR a mano o consultarlos desde el pipeline:** ECR ya emite el evento al terminar cada escaneo.

## Consecuencias

- Probado el 3/12: un hallazgo simulado de ECR (mail con 1 CRITICAL y 2 HIGH), una alarma real forzada con `set-alarm-state` (mails "ALARMA" y "RESUELTO") y los escaneos reales de las 6 imágenes del CD, sin hallazgos graves y sin mails.
- El mail crudo de `tero-alertas` queda como respaldo si la Lambda falla.
- Corre solo cuando hay un evento: queda dentro de la capa gratuita.
- Usa `LabRole` (ADR-0010).
