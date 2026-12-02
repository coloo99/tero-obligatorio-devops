# Runbook: alarma `tero-<ambiente>-cpu-alta`

## Qué significa

Algún servicio está usando más del 80 % de la CPU que tiene asignada, de forma sostenida. Si sigue subiendo, el servicio se vuelve lento y puede empezar a fallar (ver las alarmas de latencia y de 5xx).

## Condición de disparo

- Métrica: `CPUUtilization` de cada servicio de ECS (`AWS/ECS`, por `ServiceName`), promedio de 5 minutos.
- La alarma toma **el máximo de los 6 servicios** con metric math (`MAX([cpu_ui, cpu_catalog, ...])`): una sola alarma cubre todos.
- Se dispara con **más de 80 % durante 10 minutos** (2 períodos de 5 minutos seguidos).
- Sin datos no se dispara.
- Avisa por mail al topic `tero-alertas` al pasar a ALARM y al volver a OK.
- Definida en `infra/modules/observability/main.tf` (`aws_cloudwatch_metric_alarm.cpu`).

## Cómo confirmar

1. **Dashboard** `tero-<ambiente>`: gráfico *CPU por servicio*, con la línea del umbral en 80 %. Ahí se ve cuál es el servicio.
2. Mirar en el mismo dashboard si coincide con un pico de pedidos (*Tienda: pedidos*) o con un despliegue reciente.
3. Estado del servicio:

```bash
aws ecs describe-services --cluster tero-<ambiente> --services <servicio> \
  --query 'services[].[serviceName,desiredCount,runningCount,deployments[0].rolloutState]' --output table
```

4. Logs del servicio en `/tero/<ambiente>/<servicio>`: muchos pedidos, errores repetidos o un bucle.

## Qué hacer

| Causa | Acción |
| --- | --- |
| Más tráfico del normal | Subir tareas: `aws ecs update-service --cluster tero-<ambiente> --service <servicio> --desired-count 2`. El cambio permanente va en `desired_count` del tfvars (PR) |
| La tarea queda chica para la carga normal | Subir `task_cpu` en el tfvars del ambiente (PR y despliegue) |
| Empezó justo después de un despliegue (código más pesado o un bucle) | Rollback: `docs/runbooks/rollback.md`, y revisar el cambio en una rama `fix/*` |

Si no se puede resolver en 30 minutos, escalar con el gráfico de CPU y los logs del servicio.

## Cómo cerrar

- La alarma vuelve sola a OK cuando la CPU de todos los servicios baja del 80 %, y llega el mail de OK.
- Si se subieron tareas a mano, dejar el cambio en el tfvars o volver al valor anterior (el próximo despliegue lo vuelve al valor del código).
- Anotar en `docs/bitacora.md` la hora de inicio y de cierre, la causa y qué se hizo.

## Ejemplo real

No se disparó en las pruebas. Con el tráfico de prueba del 2/12/2026 la CPU de todos los servicios quedó por debajo del 5 % (`docs/evidencia/fase-5/04-dashboard.png`).
