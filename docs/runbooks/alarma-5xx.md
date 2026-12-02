# Runbook: alarma `tero-<ambiente>-5xx-alto`

## Qué significa

La tienda está devolviendo errores del lado del servidor (códigos 500 a 599) a los usuarios. Un 5xx es un pedido que falló por un problema de Tero, no del usuario: una compra que no se confirma, un catálogo que no carga, un carrito que no responde.

## Condición de disparo

- Métrica: `HTTPCode_Target_5XX_Count` del balanceador público (`AWS/ApplicationELB`), es decir, respuestas 5xx que devuelven las tareas de los servicios.
- Se dispara con **más de 10 en 5 minutos** (suma, un período de 300 segundos).
- Sin datos (sin tráfico) no se dispara (`treat_missing_data = notBreaching`).
- Avisa por mail al topic `tero-alertas` al pasar a ALARM y al volver a OK.
- Definida en `infra/modules/observability/main.tf` (`aws_cloudwatch_metric_alarm.errores_5xx`).

## Cómo confirmar

1. **Dashboard** `tero-<ambiente>` (CloudWatch → Paneles): el gráfico *Tienda: pedidos y errores 5xx* tiene que mostrar el pico. La serie *5xx de los servicios* indica errores de Tero; *5xx del balanceador* indica que el balanceador no encontró una tarea sana (servicio caído).
2. **Logs**: CloudWatch → Registros → Análisis de registros → **Consultas guardadas** → `tero-<ambiente>/errores` → rango 1h → Ejecutar. Busca en los 6 servicios las líneas con `level` `error` o `warn` o con `status` 500 o más. Mirar:
   - `service`: qué servicio respondió el error. ui casi siempre aparece porque es la puerta de entrada; el servicio que falló es el otro (catalog, carts, checkout u orders).
   - `path`: qué operación falla.
   - las líneas sin `status` del mismo servicio y en el mismo segundo: el mensaje de error real (la causa).
3. **Estado de los servicios**, por si alguno está caído o reiniciándose:

```bash
aws ecs describe-services --cluster tero-<ambiente> --services ui catalog carts checkout orders admin \
  --query 'services[].[serviceName,desiredCount,runningCount,deployments[0].rolloutState]' --output table
```

## Qué hacer

Según lo que muestren los logs:

| Causa | Acción |
| --- | --- |
| Un servicio con menos tareas corriendo que las deseadas, o reiniciándose | Ver sus logs en `/tero/<ambiente>/<servicio>`. Si es un problema de arranque (variable, base, secreto), corregirlo; mientras tanto, `aws ecs update-service --cluster tero-<ambiente> --service <servicio> --force-new-deployment` |
| Empezó justo después de un despliegue | Rollback a la versión anterior: `docs/runbooks/rollback.md` |
| Un error de código en una operación concreta (siempre el mismo `path`) | Registrar el defecto, abrir una rama `fix/*` con su PR. Si afecta a muchos usuarios, rollback mientras se arregla |
| La base o Redis no responden | Revisar el gráfico de la base en el dashboard y el estado en RDS / ElastiCache |

Si no se puede resolver en 30 minutos, escalar al responsable del servicio con el resultado de la consulta y la hora de inicio.

## Cómo cerrar

- La alarma vuelve sola a OK cuando pasa un período de 5 minutos sin superar el umbral, y llega el mail de OK.
- Comprobar el historial:

```bash
aws cloudwatch describe-alarm-history --alarm-name tero-<ambiente>-5xx-alto --history-item-type StateUpdate \
  --query 'AlarmHistoryItems[].[Timestamp,HistorySummary]' --output table
```

- Anotar en `docs/bitacora.md`: hora de inicio, de aviso y de cierre, causa y qué se hizo.

## Ejemplo real (2/12/2026, Dev)

Se provocó la alarma a propósito para probar la cadena completa (Fase 5, paso 5.8).

| Hora (UY) | Qué pasó |
| --- | --- |
| 13:50 | 30 pedidos `POST /api/checkout/prueba-alarma/submit` (confirmar un checkout que no existe): 30 respuestas 500 |
| 13:54:41 | La alarma pasó de OK a ALARM (31 respuestas 5xx en el período, umbral 10) y llegó el mail |
| ~14:00 | Dashboard: pico de 5xx de los servicios, sin 5xx del balanceador (ningún servicio caído). Consulta `tero-dev/errores`: 96 líneas, `ui` con 500 en `/api/checkout/.../submit` y `checkout` con 500 en `/checkout/.../submit` y el mensaje **"Checkout not found"** con `level` `error` |
| — | Causa: checkout sabe que el checkout no existe pero tira una excepción que termina en 500 en vez de responder 404. Es un defecto del código, registrado en `docs/informes/calidad.md`. No había nada que restaurar |
| 14:09:41 | La alarma volvió a OK (un período sin datos) y llegó el mail de OK |

Del primer error al aviso: unos 5 minutos. Ciclo completo: unos 20 minutos.

Evidencia: `docs/evidencia/fase-5/06-alarma-disparada.png`, `06b-logs-del-incidente.png`, `07-mail-alerta.png`, `08-alarma-ok.png`, `08-mail-ok.png` y `08b-historial-alarma.png`.
