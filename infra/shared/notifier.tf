# Lambda tero-alert-notifier: convierte las alarmas de CloudWatch y los escaneos de ECR
# en avisos claros, en español, que publica en el topic tero-notificaciones.
# Va en shared, como el topic de alertas: no se destruye cada noche, así que las
# suscripciones se confirman una sola vez. Sin uso no cuesta nada.

# El Learner Lab no deja crear roles de IAM: la Lambda usa LabRole, que ya existe.
data "aws_iam_role" "lab" {
  name = "LabRole"
}

# El zip se arma desde el código en src/ cada vez que cambia. No se sube al repo.
data "archive_file" "notifier" {
  type        = "zip"
  source_file = "${path.module}/../../src/alert-notifier/notifier.py"
  output_path = "${path.module}/.build/notifier.zip"
}

# Se crea antes que la función para fijar la retención; si no, Lambda lo crea sin vencimiento.
resource "aws_cloudwatch_log_group" "notifier" {
  name              = "/aws/lambda/tero-alert-notifier"
  retention_in_days = 14
}

resource "aws_lambda_function" "notifier" {
  function_name    = "tero-alert-notifier"
  description      = "Avisos claros de las alarmas de CloudWatch y de los escaneos de ECR"
  role             = data.aws_iam_role.lab.arn
  runtime          = "python3.12"
  handler          = "notifier.handler"
  filename         = data.archive_file.notifier.output_path
  source_code_hash = data.archive_file.notifier.output_base64sha256
  timeout          = 10
  memory_size      = 128

  environment {
    variables = {
      TOPIC_ARN = aws_sns_topic.notificaciones.arn
      REPO_URL  = var.repo_url
    }
  }

  depends_on = [aws_cloudwatch_log_group.notifier]
}

# Topic donde publica la Lambda. Es otro topic y no tero-alertas: si publicara en el
# mismo topic que la dispara, se volvería a disparar a sí misma.
# Sin cifrado, con la misma justificación que tero-alertas (Trivy AWS-0095): los avisos
# no llevan datos de Tero, solo nombres de alarmas, de imágenes y cantidades de hallazgos,
# y una clave propia de KMS no se justifica para eso. Detalle en docs/informes/seguridad.md.
#trivy:ignore:AWS-0095
resource "aws_sns_topic" "notificaciones" {
  name = "tero-notificaciones"
}

resource "aws_sns_topic_subscription" "notificaciones_mail" {
  topic_arn = aws_sns_topic.notificaciones.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# 1. Alarmas: cada aviso que llega a tero-alertas, de cualquier ambiente, dispara la Lambda.
resource "aws_sns_topic_subscription" "alertas_lambda" {
  topic_arn = aws_sns_topic.alertas.arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.notifier.arn
}

resource "aws_lambda_permission" "desde_sns" {
  statement_id  = "AllowInvokeFromTeroAlertas"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notifier.function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.alertas.arn
}

# 2. Escaneos de ECR: cada escaneo terminado en un repositorio de Tero dispara la Lambda.
# Solo los repositorios del proyecto: los de los laboratorios del curso no avisan.
resource "aws_cloudwatch_event_rule" "ecr_escaneo" {
  name        = "tero-ecr-escaneo"
  description = "Escaneos de imagenes de ECR terminados en los repositorios de Tero"

  event_pattern = jsonencode({
    source      = ["aws.ecr"]
    detail-type = ["ECR Image Scan"]
    detail = {
      repository-name = [for repo in aws_ecr_repository.service : repo.name]
    }
  })
}

resource "aws_cloudwatch_event_target" "ecr_escaneo" {
  rule      = aws_cloudwatch_event_rule.ecr_escaneo.name
  target_id = "tero-alert-notifier"
  arn       = aws_lambda_function.notifier.arn
}

resource "aws_lambda_permission" "desde_eventbridge" {
  statement_id  = "AllowInvokeFromEcrScanRule"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.notifier.function_name
  principal     = "events.amazonaws.com"
  source_arn    = aws_cloudwatch_event_rule.ecr_escaneo.arn
}
