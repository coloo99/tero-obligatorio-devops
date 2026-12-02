# Runbook: alarma `tero-<ambiente>-latencia-alta`

## Qué significa

La tienda responde lento: al menos el 5 % de los pedidos tarda más de 1 segundo. Los usuarios lo notan como páginas que cargan lento o compras que tardan en confirmarse, aunque no haya errores.

## Condición de disparo

- Métrica: `TargetResponseTime` del balanceador público (`AWS/ApplicationELB`), percentil 95 (p95).
- Se dispara con **p95 mayor a 1 segundo en 3 de los últimos 5 minutos** (períodos de 60 segundos). Pedir 3 de 5 evita que un pico aislado dispare la alarma.
- Sin datos (sin tráfico) no se dispara.
- Avisa por mail al topic `tero-alertas` al pasar a ALARM y al volver a OK.
- Definida en `infra/modules/observability/main.tf` (`aws_cloudwatch_metric_alarm.latencia`).

## Cómo confirmar

1. **Dashboard** `tero-<ambiente>`: gráfico *Tienda: tiempo de respuesta*, con p50 y p95 y la línea del umbral en 1 segundo. Si solo sube el p95, el problema es de algunas operaciones; si suben los dos, es general.
2. **Qué operación es lenta**: CloudWatch → Registros → Análisis de registros, con los 6 grupos `/tero/<ambiente>/*` y esta consulta:

```text
fields service, path, duration_ms
| filter ispresent(duration_ms)
| stats avg(duration_ms) as ms_promedio, max(duration_ms) as ms_max, count(*) as pedidos by service, path
| sort ms_promedio desc
| limit 20
```

   El servicio con el `ms_promedio` más alto, que no sea ui (ui suma el tiempo de los demás), es el que hay que mirar.
3. **Recursos**: en el mismo dashboard, *CPU por servicio*, *Memoria por servicio* y *Base de datos: CPU y conexiones*.

## Qué hacer

| Causa | Acción |
| --- | --- |
| CPU o memoria de un servicio cerca del límite | Ver también `docs/runbooks/alarma-cpu.md`. Subir tareas: `aws ecs update-service --cluster tero-<ambiente> --service <servicio> --desired-count 2`; el cambio permanente va en `desired_count` o `task_cpu` del tfvars |
| CPU de la base alta o muchas conexiones | Revisar qué operación usa la base (catalog, carts, orders); a largo plazo, `db_instance_class` más grande en el tfvars |
| Empezó justo después de un despliegue | Rollback: `docs/runbooks/rollback.md` |
| Picos de tráfico (muchos pedidos en el gráfico de pedidos) | Subir tareas de ui y del servicio más lento, como arriba |

Si no se puede resolver en 30 minutos, escalar con el resultado de la consulta y los gráficos del dashboard.

## Cómo cerrar

- La alarma vuelve sola a OK cuando el p95 queda por debajo de 1 segundo, y llega el mail de OK.
- Si se subieron tareas a mano, dejar el cambio en el tfvars (PR) o volver al valor anterior: Terraform lo vuelve al valor del código en el próximo despliegue.
- Anotar en `docs/bitacora.md` la hora de inicio y de cierre, la causa y qué se hizo.

## Ejemplo real

No se disparó en las pruebas. Con el tráfico de prueba del 2/12/2026 (unos 600 pedidos en 10 minutos) el p95 quedó en pocos milisegundos, muy por debajo del umbral (`docs/evidencia/fase-5/04-dashboard.png`).
