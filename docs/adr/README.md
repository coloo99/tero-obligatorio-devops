# Decisiones de arquitectura (ADRs)

Cada ADR explica una decisión: el contexto, qué se decidió, qué alternativas se descartaron y qué consecuencias tiene. Las decisiones se anotaron en el momento en que se tomaron, en `docs/decisiones-pendientes.md`, y acá se agrupan por tema.

| ADR | Tema |
| --- | --- |
| [ADR-0001](0001-repositorio-publico-sin-historial.md) | Repositorio público y nuevo, sin el historial original |
| [ADR-0002](0002-flujo-de-trabajo-y-revision.md) | GitHub Flow con revisión obligatoria desde una segunda cuenta |
| [ADR-0003](0003-imagenes-de-contenedor.md) | Imágenes de contenedor mínimas, en dos etapas y sin root |
| [ADR-0004](0004-politica-de-vulnerabilidades.md) | El pipeline bloquea toda vulnerabilidad CRITICAL o HIGH |
| [ADR-0005](0005-quality-gate-sin-cobertura.md) | Quality gate de SonarCloud sin cobertura |
| [ADR-0006](0006-estado-de-terraform.md) | Estado de Terraform en S3, separado en shared y envs, un workspace por ambiente |
| [ADR-0007](0007-computo-ecs-fargate.md) | Servicios en ECS Fargate con un módulo reutilizable y ALB interno |
| [ADR-0008](0008-datos-rds-y-elasticache.md) | PostgreSQL en RDS y Redis en ElastiCache |
| [ADR-0009](0009-red-sin-nat.md) | Tareas en subredes públicas sin NAT Gateway, con la salida limitada |
| [ADR-0010](0010-secretos-e-identidades.md) | Secretos fuera de Terraform y LabRole como identidad |
| [ADR-0011](0011-build-once-y-promocion.md) | Cada imagen se construye una vez y el mismo tag se promueve hasta Prod |
| [ADR-0012](0012-entrega-continua.md) | Entrega continua con aprobaciones y un único camino de despliegue |
| [ADR-0013](0013-credenciales-del-learner-lab.md) | Las credenciales del Learner Lab se cargan en GitHub con un script |
| [ADR-0014](0014-observabilidad.md) | Logs en JSON, tres alarmas y avisos por SNS |
| [ADR-0015](0015-lambda-de-avisos.md) | Una Lambda convierte las alarmas y los escaneos de ECR en avisos claros |

## De cada decisión anotada a su ADR

| Fecha | Decisión | ADR |
| --- | --- | --- |
| 18/11/2026 | Repositorio público en GitHub | [0001](0001-repositorio-publico-sin-historial.md) |
| 18/11/2026 | Repositorio nuevo sin el historial original | [0001](0001-repositorio-publico-sin-historial.md) |
| 19/11/2026 | Revisión de PRs con una segunda cuenta de GitHub | [0002](0002-flujo-de-trabajo-y-revision.md) |
| 19/11/2026 | Un workspace de Terraform por ambiente (dev, test, prod) | [0006](0006-estado-de-terraform.md) |
| 19/11/2026 | ALB interno con reglas por path para la comunicación entre servicios | [0007](0007-computo-ecs-fargate.md) |
| 19/11/2026 | Redis en ElastiCache | [0008](0008-datos-rds-y-elasticache.md) |
| 19/11/2026 | Escaneo de IaC con Trivy (modo config) | [0004](0004-politica-de-vulnerabilidades.md) |
| 19/11/2026 | Imagen final de Go (catalog, orders): distroless/static con usuario nonroot | [0003](0003-imagenes-de-contenedor.md) |
| 19/11/2026 | Imagen final de Python (carts): python:3.12-slim con usuario 10001 | [0003](0003-imagenes-de-contenedor.md) |
| 19/11/2026 | Imagen final de Node (ui, admin, checkout): node:22-alpine con usuario node | [0003](0003-imagenes-de-contenedor.md) |
| 19/11/2026 | Builds en dos etapas (multi-stage) en los 6 servicios | [0003](0003-imagenes-de-contenedor.md) |
| 22/11/2026 | Interpretación del punto 5.2: el pipeline bloquea toda vulnerabilidad CRITICAL o HIGH; una sin parche solo pasa si se justifica por escrito… | [0004](0004-politica-de-vulnerabilidades.md) |
| 22/11/2026 | El quality gate de SonarCloud no usa cobertura | [0005](0005-quality-gate-sin-cobertura.md) |
| 22/11/2026 | Actions de terceros fijadas por SHA de commit, no por tag | [0004](0004-politica-de-vulnerabilidades.md) |
| 22/11/2026 | Imagen final de Python (carts): python:3.12-alpine. Reemplaza la decisión del 19/11 (slim) | [0003](0003-imagenes-de-contenedor.md) |
| 22/11/2026 | Imágenes finales de Node sin npm, npx, yarn ni corepack | [0003](0003-imagenes-de-contenedor.md) |
| 22/11/2026 | Checkout se actualiza dentro de NestJS 11 | [0004](0004-politica-de-vulnerabilidades.md) |
| 24/11/2026 | Bucket del estado de Terraform creado a mano, una sola vez, con versionado, sin acceso público y cifrado; bloqueo con `use_lockfile` | [0006](0006-estado-de-terraform.md) |
| 24/11/2026 | Dos estados separados: `infra/shared` (ECR y secretos del admin) e `infra/envs` (un workspace por ambiente) | [0006](0006-estado-de-terraform.md) |
| 24/11/2026 | Tres módulos propios (network, data, ecs-service); ecs-service se usa con `for_each` para los 6 servicios | [0007](0007-computo-ecs-fargate.md) |
| 24/11/2026 | Un archivo `tfvars` por ambiente y una guarda (`terraform_data`) que frena el plan si el workspace no coincide con el ambiente del tfvars | [0006](0006-estado-de-terraform.md) |
| 24/11/2026 | La contraseña de RDS la genera y la guarda RDS (`manage_master_user_password`); las tareas la reciben como referencia de Secrets Manager… | [0010](0010-secretos-e-identidades.md) |
| 24/11/2026 | Secretos del admin (usuario, clave y JWT) creados vacíos en `infra/shared` y cargados a mano con la CLI | [0010](0010-secretos-e-identidades.md) |
| 24/11/2026 | Subredes públicas para las tareas de ECS, con IP pública y sin NAT Gateway; RDS y Redis en subredes privadas | [0009](0009-red-sin-nat.md) |
| 24/11/2026 | `LabRole` como rol de ejecución y de tarea en ECS | [0010](0010-secretos-e-identidades.md) |
| 24/11/2026 | ALB público solo con HTTP (puertos 80 y 8081) | [0009](0009-red-sin-nat.md) |
| 24/11/2026 | ECR con tags inmutables, escaneo al subir y una política que guarda las últimas 20 imágenes; el tag es el SHA corto del commit | [0011](0011-build-once-y-promocion.md) |
| 24/11/2026 | Una tarea de ECS de un solo uso (db-init) crea las bases y los permisos después de cada apply | [0008](0008-datos-rds-y-elasticache.md) |
| 24/11/2026 | Circuit breaker con rollback en los servicios de ECS y health checks en `/health` | [0007](0007-computo-ecs-fargate.md) |
| 25/11/2026 | `rds.force_ssl = 0` en el grupo de parámetros de PostgreSQL | [0008](0008-datos-rds-y-elasticache.md) |
| 25/11/2026 | Salida de las tareas limitada a HTTPS hacia internet y a los puertos 80, 5432 y 6379 dentro de la VPC | [0009](0009-red-sin-nat.md) |
| 27/11/2026 | Arreglo en el código de catalog: la contraseña de la base se lee directo del entorno | [0008](0008-datos-rds-y-elasticache.md) |
| 29/11/2026 | Construir cada imagen una sola vez, con el SHA corto del commit como tag, y promover ese mismo tag de Dev a Test y a Prod | [0011](0011-build-once-y-promocion.md) |
| 29/11/2026 | Test y Prod con aprobación obligatoria de la cuenta revisora (Required reviewers), Prevent self-review, sin bypass de administradores y… | [0012](0012-entrega-continua.md) |
| 29/11/2026 | Un solo workflow de despliegue (`desplegar.yml` + `scripts/cd/desplegar.sh`) que usan el CD y el rollback | [0012](0012-entrega-continua.md) |
| 29/11/2026 | El CD llama al CI (`workflow_call`) antes de publicar, y el CI ya no corre solo en el push a `main` | [0012](0012-entrega-continua.md) |
| 29/11/2026 | Las credenciales del Learner Lab se cargan en los secrets del repo con un script (`scripts/cargar-credenciales-github.sh`) en cada sesión | [0013](0013-credenciales-del-learner-lab.md) |
| 02/12/2026 | Logs en JSON con los mismos campos en los 6 servicios (`time`, `level`, `service`, `msg`; los pedidos agregan `method`, `path`, `status` y… | [0014](0014-observabilidad.md) |
| 02/12/2026 | El código de logs se copia en cada servicio (`log.ts` en ui y admin, `logging.go` en catalog y orders) y esas copias no cuentan como… | [0014](0014-observabilidad.md) |
| 02/12/2026 | El topic de alertas (`tero-alertas`) y la suscripción por mail van en `infra/shared`; el mail se pasa con `-var` | [0014](0014-observabilidad.md) |
| 02/12/2026 | Tres alarmas: 5xx de la tienda (más de 10 en 5 minutos), latencia p95 (más de 1 s en 3 de 5 minutos) y CPU (más de 80 % durante 10 minutos) | [0014](0014-observabilidad.md) |
| 02/12/2026 | Topic de SNS sin cifrado (excepción AWS-0095 de Trivy y `terraform:S6327` de SonarCloud aceptadas) | [0014](0014-observabilidad.md) |
| 03/12/2026 | Una Lambda (`tero-alert-notifier`, Python) arma los avisos de las alarmas y de los escaneos de ECR | [0015](0015-lambda-de-avisos.md) |
| 03/12/2026 | La Lambda, su regla y el topic nuevo van en `infra/shared` | [0015](0015-lambda-de-avisos.md) |
| 03/12/2026 | La Lambda publica en un topic aparte (`tero-notificaciones`) y se suscribe a `tero-alertas` | [0015](0015-lambda-de-avisos.md) |
| 03/12/2026 | Los escaneos de ECR llegan a la Lambda por una regla de EventBridge (`tero-ecr-escaneo`, evento "ECR Image Scan" de los 6 repositorios) | [0015](0015-lambda-de-avisos.md) |
| 03/12/2026 | La Lambda usa `LabRole` | [0010](0010-secretos-e-identidades.md) |
| 03/12/2026 | `probar.py` solo abre los eventos de la carpeta `eventos/` | [0015](0015-lambda-de-avisos.md) |
