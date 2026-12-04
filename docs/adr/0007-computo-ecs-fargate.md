# ADR-0007: Servicios en ECS Fargate con un módulo reutilizable y ALB interno

Fecha: 19/11/2026 · Estado: Aceptada (completada el 24/11/2026)

## Contexto

Tero son 6 microservicios que en local se encuentran por nombre gracias a `docker compose`. En AWS cada uno necesita su task definition, su servicio, su target group, su regla de balanceador y su grupo de logs. La letra pide módulos de Terraform reutilizables. Además, un despliegue que no levanta no puede dejar el servicio caído.

## Decisión

- **ECS Fargate,** un servicio por microservicio, como en el lab de ECS (T06).
- **Tres módulos propios** (`network`, `data`, `ecs-service`, más `observability` en la Fase 5). `ecs-service` se usa con `for_each` para los 6 servicios.
- **ALB público** para la tienda (puerto 80) y el admin (8081); **ALB interno** con una regla por ruta (`/catalog`, `/carts`, `/checkout`, `/orders`) para la comunicación entre servicios. La URL interna se pasa en las mismas variables de entorno que en local, así que el código no cambia.
- **Circuit breaker con rollback** en los servicios y health checks en `/health`.

## Alternativas consideradas

- **Un solo archivo con todos los recursos:** repetiría seis veces lo mismo.
- **Módulos públicos del registro:** más difíciles de explicar línea por línea y con muchas opciones que no se usan.
- **ECS Service Connect:** no se vio en el curso; el ALB interno usa lo mismo que el lab (balanceador y target groups) y no requiere cambios en el código.

## Consecuencias

- Agregar o cambiar un servicio es una entrada en el mapa de servicios de `infra/envs/main.tf`.
- Si una versión nueva no levanta, ECS corta el despliegue después de unos pocos intentos y vuelve a la anterior (se vio el 27/11 con catalog). El paso 4 de `desplegar.sh` lo detecta y falla el despliegue.
- El ALB interno es un recurso más que se paga por hora.
