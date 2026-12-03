output "repository_urls" {
  description = "URL de cada repositorio de ECR"
  value       = { for name, repo in aws_ecr_repository.service : name => repo.repository_url }
}

output "admin_secret_names" {
  description = "Nombre del secreto del admin de cada ambiente"
  value       = { for env, secret in aws_secretsmanager_secret.admin : env => secret.name }
}

output "alerts_topic_arn" {
  description = "Topic de SNS al que avisan las alarmas de los tres ambientes"
  value       = aws_sns_topic.alertas.arn
}

output "notifier_function_name" {
  description = "Lambda que arma los avisos de alarmas y escaneos de ECR"
  value       = aws_lambda_function.notifier.function_name
}

output "notifications_topic_arn" {
  description = "Topic de SNS donde la Lambda publica los avisos"
  value       = aws_sns_topic.notificaciones.arn
}
