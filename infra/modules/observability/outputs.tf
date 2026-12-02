output "dashboard_name" {
  description = "Nombre del dashboard de CloudWatch"
  value       = aws_cloudwatch_dashboard.this.dashboard_name
}

output "alarm_names" {
  description = "Nombres de las tres alarmas"
  value = [
    aws_cloudwatch_metric_alarm.errores_5xx.alarm_name,
    aws_cloudwatch_metric_alarm.latencia.alarm_name,
    aws_cloudwatch_metric_alarm.cpu.alarm_name,
  ]
}

output "errors_query_name" {
  description = "Consulta guardada de Logs Insights con los errores de los servicios"
  value       = aws_cloudwatch_query_definition.errores.name
}
