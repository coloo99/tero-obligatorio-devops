variable "name" {
  description = "Prefijo de los nombres (tero-<ambiente>)"
  type        = string
}

variable "region" {
  description = "Región de AWS (la usan los gráficos del dashboard)"
  type        = string
}

variable "alb_arn_suffix" {
  description = "Sufijo del ARN del balanceador público (dimensión LoadBalancer de sus métricas)"
  type        = string
}

variable "cluster_name" {
  description = "Cluster de ECS del ambiente"
  type        = string
}

variable "services" {
  description = "Servicios de ECS del ambiente"
  type        = list(string)
}

variable "log_group_names" {
  description = "Grupos de logs de los servicios en CloudWatch Logs"
  type        = list(string)
}

variable "db_identifier" {
  description = "Identificador de la instancia de PostgreSQL"
  type        = string
}

variable "alarm_topic_arn" {
  description = "Topic de SNS al que avisan las alarmas (creado en infra/shared)"
  type        = string
}
