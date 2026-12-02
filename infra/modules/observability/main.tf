# Observabilidad de un ambiente: tres alarmas con aviso por mail, un dashboard y una
# consulta guardada de Logs Insights. Se crea y se destruye con el ambiente.
# Las métricas por servicio salen de ECS y de Container Insights (prendido en el
# cluster) y los logs de los grupos /tero/<ambiente>/<servicio> en formato JSON.

locals {
  alb = { LoadBalancer = var.alb_arn_suffix }

  # Consulta de Logs Insights sobre los 6 grupos de logs: errores, avisos y 5xx.
  consulta_errores = <<-EOT
    fields @timestamp, service, level, msg, method, path, status, duration_ms
    | filter level in ["error", "warn"] or status >= 500
    | sort @timestamp desc
    | limit 100
  EOT

  fuentes_logs = join(" | ", [for g in var.log_group_names : "SOURCE '${g}'"])
}

# ── Alarmas ──────────────────────────────────────────────────────────────────
# Las tres avisan al topic al dispararse y al volver a OK. Sin datos (por ejemplo,
# sin tráfico) no se disparan. Cada una tiene su runbook en docs/runbooks/.

resource "aws_cloudwatch_metric_alarm" "errores_5xx" {
  alarm_name          = "${var.name}-5xx-alto"
  alarm_description   = "Mas de 10 respuestas 5xx de la tienda en 5 minutos. Runbook: docs/runbooks/alarma-5xx.md"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "HTTPCode_Target_5XX_Count"
  dimensions          = local.alb
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 10
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
  ok_actions          = [var.alarm_topic_arn]
}

resource "aws_cloudwatch_metric_alarm" "latencia" {
  alarm_name          = "${var.name}-latencia-alta"
  alarm_description   = "Tiempo de respuesta p95 de la tienda mayor a 1 segundo en 3 de los ultimos 5 minutos. Runbook: docs/runbooks/alarma-latencia.md"
  namespace           = "AWS/ApplicationELB"
  metric_name         = "TargetResponseTime"
  dimensions          = local.alb
  extended_statistic  = "p95"
  period              = 60
  evaluation_periods  = 5
  datapoints_to_alarm = 3
  threshold           = 1
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
  ok_actions          = [var.alarm_topic_arn]
}

# La CPU del servicio más cargado: el máximo de los 6 con metric math, así una
# sola alarma cubre todos los servicios.
resource "aws_cloudwatch_metric_alarm" "cpu" {
  alarm_name          = "${var.name}-cpu-alta"
  alarm_description   = "La CPU de algun servicio supera el 80% durante 10 minutos. Runbook: docs/runbooks/alarma-cpu.md"
  evaluation_periods  = 2
  threshold           = 80
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [var.alarm_topic_arn]
  ok_actions          = [var.alarm_topic_arn]

  dynamic "metric_query" {
    for_each = var.services
    content {
      id          = "cpu_${metric_query.value}"
      return_data = false
      metric {
        namespace   = "AWS/ECS"
        metric_name = "CPUUtilization"
        dimensions  = { ClusterName = var.cluster_name, ServiceName = metric_query.value }
        stat        = "Average"
        period      = 300
      }
    }
  }

  metric_query {
    id          = "cpu_maxima"
    expression  = "MAX([${join(", ", [for s in var.services : "cpu_${s}"])}])"
    label       = "CPU del servicio mas cargado (%)"
    return_data = true
  }
}

# ── Consulta guardada ────────────────────────────────────────────────────────

resource "aws_cloudwatch_query_definition" "errores" {
  name            = "${var.name}/errores"
  log_group_names = var.log_group_names
  query_string    = local.consulta_errores
}

# ── Dashboard ────────────────────────────────────────────────────────────────

resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.name
  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric", x = 0, y = 0, width = 12, height = 6
        properties = {
          title   = "Tienda: pedidos y errores 5xx (por minuto)"
          region  = var.region
          view    = "timeSeries"
          stat    = "Sum"
          period  = 60
          metrics = [
            ["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { label = "Pedidos" }],
            ["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "5xx de los servicios" }],
            ["AWS/ApplicationELB", "HTTPCode_ELB_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { label = "5xx del balanceador" }],
          ]
        }
      },
      {
        type = "metric", x = 12, y = 0, width = 12, height = 6
        properties = {
          title  = "Tienda: tiempo de respuesta (segundos)"
          region = var.region
          view   = "timeSeries"
          period = 60
          metrics = [
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p50", label = "p50" }],
            ["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p95", label = "p95" }],
          ]
          annotations = { horizontal = [{ value = 1, label = "Umbral de la alarma (p95)" }] }
        }
      },
      {
        type = "metric", x = 0, y = 6, width = 8, height = 6
        properties = {
          title   = "CPU por servicio (%)"
          region  = var.region
          view    = "timeSeries"
          stat    = "Average"
          period  = 60
          metrics = [for s in var.services : ["AWS/ECS", "CPUUtilization", "ClusterName", var.cluster_name, "ServiceName", s, { label = s }]]
          annotations = { horizontal = [{ value = 80, label = "Umbral de la alarma" }] }
        }
      },
      {
        type = "metric", x = 8, y = 6, width = 8, height = 6
        properties = {
          title   = "Memoria por servicio (%)"
          region  = var.region
          view    = "timeSeries"
          stat    = "Average"
          period  = 60
          metrics = [for s in var.services : ["AWS/ECS", "MemoryUtilization", "ClusterName", var.cluster_name, "ServiceName", s, { label = s }]]
        }
      },
      {
        type = "metric", x = 16, y = 6, width = 8, height = 6
        properties = {
          title   = "Tareas corriendo por servicio"
          region  = var.region
          view    = "timeSeries"
          stat    = "Average"
          period  = 60
          metrics = [for s in var.services : ["ECS/ContainerInsights", "RunningTaskCount", "ClusterName", var.cluster_name, "ServiceName", s, { label = s }]]
        }
      },
      {
        type = "metric", x = 0, y = 12, width = 8, height = 6
        properties = {
          title  = "Base de datos: CPU (%) y conexiones"
          region = var.region
          view   = "timeSeries"
          stat   = "Average"
          period = 60
          metrics = [
            ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_identifier, { label = "CPU" }],
            ["AWS/RDS", "DatabaseConnections", "DBInstanceIdentifier", var.db_identifier, { label = "Conexiones", yAxis = "right" }],
          ]
        }
      },
      {
        type = "alarm", x = 8, y = 12, width = 16, height = 6
        properties = {
          title = "Estado de las alarmas"
          alarms = [
            aws_cloudwatch_metric_alarm.errores_5xx.arn,
            aws_cloudwatch_metric_alarm.latencia.arn,
            aws_cloudwatch_metric_alarm.cpu.arn,
          ]
        }
      },
      {
        type = "log", x = 0, y = 18, width = 24, height = 8
        properties = {
          title  = "Ultimos errores, avisos y 5xx de los 6 servicios"
          region = var.region
          view   = "table"
          query  = "${local.fuentes_logs} | ${replace(trimspace(local.consulta_errores), "\n", " ")}"
        }
      },
    ]
  })
}
