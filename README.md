# Tero: tienda en microservicios en AWS con CI/CD

Tero es una tienda en línea basada en microservicios: catálogo de productos por categoría, carrito, checkout y consulta de órdenes, más un panel de administración para gestionar productos y ver órdenes.

Este repositorio es el resultado de la consultoría DevOps sobre Tero (obligatorio del Certificado en DevOps, ORT). El código de la aplicación se recibió funcionando solo en local con `docker compose`, con contraseñas en el código y sin pipeline. Se hizo lo siguiente:

- **Contenedores endurecidos:** Dockerfiles multi-stage con usuario sin privilegios, lockfiles, sin credenciales en el código ni en el historial (`.env` fuera del repo).
- **Integración continua (GitHub Actions):** detección de secretos (Gitleaks), SAST (Semgrep), dependencias e imágenes (Trivy), Terraform (Trivy config), calidad (SonarCloud) y tests de integración (Newman). Cada control es un quality gate: si falla, el PR no se mergea.
- **Infraestructura como código (Terraform):** red, ECS Fargate, RDS PostgreSQL, ElastiCache Redis, balanceadores, ECR y Secrets Manager, con estado remoto en S3 y un workspace por ambiente (dev, test, prod).
- **Entrega continua:** cada imagen se construye una vez con el SHA corto del commit y se promueve de Dev a Test y a Prod con aprobación manual; rollback a cualquier tag publicado.
- **Observabilidad:** logs en JSON en los 6 servicios, dashboard y alarmas de CloudWatch con runbooks, y una Lambda que convierte las alarmas y los escaneos de ECR en avisos claros por mail.
- **Documentación:** decisiones (ADRs), informes de calidad y seguridad, runbooks, bitácora y evidencias de cada fase.

> Los nombres técnicos (servicios `catalog`, `carts`, `orders`, `checkout`, variables `RETAIL_*`, usuario de base de datos `retail_user`) se mantienen tal como los dejó el equipo de desarrollo original.

---

## Arquitectura

### En AWS

Diagrama completo en [docs/diagramas/arquitectura.md](docs/diagramas/arquitectura.md).

```mermaid
flowchart TB
    usuario([Usuario]) -->|HTTP :80| alb
    adminuser([Administrador]) -->|HTTP :8081| alb

    subgraph vpc["VPC por ambiente (2 zonas de disponibilidad)"]
        subgraph publicas["Subredes públicas"]
            alb["ALB público<br/>:80 tienda · :8081 admin"]
            albint["ALB interno<br/>reglas por path"]
            subgraph ecs["ECS Fargate (un servicio por microservicio)"]
                ui[ui]
                admin[admin]
                catalog[catalog]
                carts[carts]
                checkout[checkout]
                orders[orders]
            end
        end
        subgraph privadas["Subredes privadas"]
            rds[("RDS PostgreSQL<br/>catalogdb · cartdb · orders")]
            redis[("ElastiCache Redis")]
        end
    end

    alb --> ui
    alb --> admin
    ui --> albint
    checkout --> albint
    albint --> catalog & carts & checkout & orders
    catalog & carts & orders & admin --> rds
    checkout --> redis

    ecr[(ECR: 6 repositorios)] -.imágenes.-> ecs
    sm[(Secrets Manager)] -.credenciales.-> ecs
    ecs -.logs JSON.-> cw[CloudWatch: logs, dashboard, alarmas]
    cw -->|SNS tero-alertas| lambda[Lambda tero-alert-notifier]
    ecr -->|EventBridge: escaneo| lambda
    lambda -->|SNS tero-notificaciones| mail([Mail])
```

- Los balanceadores y las tareas de ECS van en subredes públicas (con IP pública y sin NAT Gateway, para no pagar NAT en el Learner Lab); los security groups solo dejan entrar tráfico desde los balanceadores. RDS y Redis van en subredes privadas y solo aceptan conexiones de las tareas.
- Las contraseñas no están en Terraform ni en el repo: la de RDS la genera y guarda RDS en Secrets Manager, y las del admin están en el secreto `tero/<ambiente>/admin`. ECS las inyecta como variables de entorno al arrancar cada tarea.
- Lo compartido entre ambientes (ECR, secretos del admin, alertas y la Lambda) está en `infra/shared` y no se destruye; cada ambiente está en `infra/envs`, en su workspace.

### Microservicios

| Servicio | Lenguaje | Framework | Persistencia | Puerto local |
| --- | --- | --- | --- | --- |
| **ui** | TypeScript | Express (Node.js 22) | — | 8080 |
| **catalog** | Go 1.26 (compila con 1.27) | Gin + GORM | PostgreSQL (`catalogdb`) | — |
| **carts** | Python 3.12 | FastAPI | PostgreSQL (`cartdb`) | — |
| **checkout** | TypeScript | NestJS (Node.js 22) | Redis | — |
| **orders** | Go 1.26 (compila con 1.27) | Gin + GORM | PostgreSQL (`orders`) | — |
| **admin** | TypeScript | Express (Node.js 22) | PostgreSQL (acceso directo) | 8081 |

| Origen | Destino | Para qué |
| --- | --- | --- |
| ui | catalog, carts, checkout, orders | Productos, carrito, pago y órdenes (HTTP) |
| checkout | orders | Crear la orden al confirmar el pago (HTTP) |
| checkout | Redis | Sesión de checkout |
| catalog, carts, orders | PostgreSQL | Cada uno su base |
| admin | PostgreSQL | Lectura y edición directa de productos y órdenes |

---

## Prerrequisitos

Versiones con las que se trabajó (de [docs/evidencia/fase-0/versiones.txt](docs/evidencia/fase-0/versiones.txt)):

| Herramienta | Versión | Para qué |
| --- | --- | --- |
| Docker Desktop (con Docker Compose v2) | 29.9 | Correr Tero en local y construir las imágenes |
| Git | 2.56 | Control de versiones |
| Node.js | 24.16 | Newman (tests de integración) en local |
| GitHub CLI (`gh`) | 2.103 | PRs, checks, secrets del repo y corridas del pipeline |
| AWS CLI | 2.41 | Operar AWS (credenciales del Learner Lab) |
| Terraform | 1.17 | Infraestructura |

En Windows se usa Git Bash para todos los comandos de este README. Para AWS hace falta una cuenta (en este proyecto, el AWS Academy Learner Lab, región `us-east-1`).

---

## Correr en local

```bash
cp .env.example .env              # completar los valores (ver la tabla de variables)
openssl rand -base64 32           # valor para ADMIN_JWT_SECRET (32 caracteres o más)
docker compose up --build -d      # levanta todo en segundo plano
docker compose ps                 # todos en running y db en healthy
```

| Servicio | URL |
| --- | --- |
| Tienda | http://localhost:8080 |
| Admin | http://localhost:8081 (usuario y contraseña de `ADMIN_USERNAME` y `ADMIN_PASSWORD`) |

`.env` está en `.gitignore`: nunca se sube al repositorio. PostgreSQL y Redis no exponen puertos hacia afuera; `init-db.sql` crea `catalogdb`, `cartdb` y la tabla del carrito en el primer arranque.

```bash
# Tests de integración, con el entorno levantado
npx newman run tests/newman/tero.postman_collection.json -e tests/newman/local.postman_environment.json

docker compose logs -f <servicio>     # logs de un servicio
docker compose down                   # detener
docker compose down -v                # detener y borrar la base (vuelve a correr init-db.sql)
```

---

## Variables de entorno

| Variable | Servicio | Qué es | En local | En AWS |
| --- | --- | --- | --- | --- |
| `DB_USER` | db, admin, catalog, carts, orders | Usuario de PostgreSQL (dejar `retail_user`) | `.env` | Terraform (usuario de RDS) |
| `DB_PASSWORD` | db, admin, catalog, carts, orders | Contraseña de PostgreSQL | `.env` | Secrets Manager (la genera RDS) |
| `ADMIN_USERNAME` | admin | Usuario del panel | `.env` | Secrets Manager `tero/<amb>/admin` |
| `ADMIN_PASSWORD` | admin | Contraseña del panel | `.env` | Secrets Manager `tero/<amb>/admin` |
| `ADMIN_JWT_SECRET` | admin | Secreto para firmar los tokens (32 caracteres o más) | `.env` | Secrets Manager `tero/<amb>/admin` |
| `RETAIL_UI_ENDPOINTS_CATALOG`, `_CARTS`, `_CHECKOUT`, `_ORDERS` | ui | URL de cada servicio | `docker-compose.yml` | Terraform (ALB interno) |
| `RETAIL_CATALOG_PERSISTENCE_*` | catalog | Proveedor, host, base, usuario y contraseña | `docker-compose.yml` | Terraform y Secrets Manager |
| `CART_POSTGRES_*`, `CART_PERSISTENCE_PROVIDER` | carts | Host, puerto, base, usuario y contraseña | `docker-compose.yml` | Terraform y Secrets Manager |
| `RETAIL_ORDERS_PERSISTENCE_*` | orders | Host, base, usuario y contraseña | `docker-compose.yml` | Terraform y Secrets Manager |
| `RETAIL_CHECKOUT_PERSISTENCE_PROVIDER`, `_REDIS_URL` | checkout | Proveedor (`redis`) y URL de Redis | `docker-compose.yml` | Terraform (ElastiCache) |
| `RETAIL_CHECKOUT_ENDPOINTS_ORDERS` | checkout | URL de orders | `docker-compose.yml` | Terraform (ALB interno) |
| `APP_VERSION` | ui | Versión que muestra `/version` | `local` | Tag de la imagen (SHA corto del commit) |

Solo las cinco primeras van en `.env`; el resto ya está definido en `docker-compose.yml` y en `infra/envs/main.tf`.

---

## Preparación única en AWS

### 1. Bucket del estado de Terraform

El estado se guarda en S3. Es el único recurso que se crea a mano, una sola vez, y no se borra nunca. Va con versionado (para poder volver a un estado anterior) y con el acceso público bloqueado; S3 lo cifra por defecto.

```bash
bucket="tero-tfstate-$(gh api user --jq .login | tr '[:upper:]' '[:lower:]')"
aws s3api create-bucket --bucket "$bucket" --region us-east-1
aws s3api put-bucket-versioning --bucket "$bucket" --versioning-configuration Status=Enabled
aws s3api put-public-access-block --bucket "$bucket" --public-access-block-configuration "BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true"
aws s3api get-bucket-encryption --bucket "$bucket"
```

Bucket del proyecto: `tero-tfstate-coloo99`. El bloqueo usa `use_lockfile` (un archivo `.tflock` en el mismo bucket), sin tabla de DynamoDB.

### 2. Recursos compartidos (`infra/shared`)

ECR, los secretos del admin, las alertas y la Lambda. Se aplica una vez (y otra vez cuando cambian); el mail no queda en el repo:

```bash
cd infra/shared
terraform init
terraform apply -var "alert_email=<tu mail>"
```

Después hay que confirmar las dos suscripciones que llegan por mail (`tero-alertas` y `tero-notificaciones`) y cargar las credenciales del admin de cada ambiente, como dice [docs/runbooks/rotar-credencial.md](docs/runbooks/rotar-credencial.md).

### 3. GitHub

- Secrets del repo: `SONAR_TOKEN` (una vez) y las credenciales de AWS (en cada sesión, ver Operación diaria).
- Environments `test` y `prod` con revisor obligatorio, sin auto-aprobación y solo desde `main`.
- Protección de `main` (Settings → Branches): PR obligatorio con una aprobación, que se descarta si entran commits nuevos; los 12 jobs del CI como checks requeridos (`secretos`, `sast`, `sca`, `iac`, `calidad`, `test` y las 6 `imagenes`), con la rama al día con `main`; sin excepción para administradores, sin force push y sin borrar la rama. El check de SonarCloud no se marca aparte porque `calidad` ya espera su quality gate. Capturas: `docs/evidencia/fase-2/08-branch-protection.png` (y `08b`, `08c`) y `docs/evidencia/fase-3/01d-proteccion-iac.png`, cuando se agregó `iac`.

---

## Operación diaria (Learner Lab)

### Al empezar

1. **Start Lab** y anotar el saldo.
2. Copiar las credenciales de **AWS Details** a `~/.aws/credentials` (perfil `default`) y comprobar con `aws sts get-caller-identity`.
3. Cargarlas en los secrets del repo para el pipeline:

```bash
bash scripts/cargar-credenciales-github.sh
```

Las credenciales del lab vencen a las 4 horas: si el pipeline falla con `ExpiredToken`, se vuelven a copiar, se corre el script y se relanzan los jobs con `gh run rerun <id> --failed`.

### Al terminar: apagar los ambientes

```bash
cd infra/envs
terraform workspace select dev
terraform destroy -var-file=dev.tfvars -var "image_tag=$(git rev-parse HEAD | cut -c1-7)"
```

Después, revisar que no quedó nada que cobre (los 7 tienen que dar vacío):

```bash
aws ec2 describe-instances --filters Name=instance-state-name,Values=running --query 'Reservations[].Instances[].[InstanceId,InstanceType]' --output text
aws ec2 describe-nat-gateways --filter Name=state,Values=available --query 'NatGateways[].NatGatewayId' --output text
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output text
aws rds describe-db-instances --query 'DBInstances[].[DBInstanceIdentifier,DBInstanceStatus]' --output text
aws ecs list-clusters --output text
aws eks list-clusters --output text
aws elasticache describe-cache-clusters --query 'CacheClusters[].CacheClusterId' --output text
```

Anotar el saldo y **End Lab**. `infra/shared` no se destruye: sin uso no cuesta nada (ECR cobra solo el almacenamiento de las imágenes, que se limita a las últimas 20 por repositorio).

---

## Desplegar

### Con el pipeline (lo normal)

```text
PR a main → CI (12 jobs + check de SonarCloud) → revisión y merge
          → CD: ci → publicar 6 imágenes en ECR (tag = SHA corto) → Dev
                → [aprobación] Test + Newman → [aprobación] Prod
```

- El CD ([.github/workflows/cd.yml](.github/workflows/cd.yml)) corre en cada push a `main` que cambie código; los cambios que son solo de `docs/` o de `.md` no despliegan. También se puede lanzar a mano desde Actions → CD → Run workflow.
- Antes del merge hay que cargar las credenciales del día en GitHub; si no, `publicar` falla con `ExpiredToken`.
- Cada ambiente se despliega con [scripts/cd/desplegar.sh](scripts/cd/desplegar.sh): comprueba que el tag está en ECR, aplica Terraform, corre `db-init` si la base es nueva, espera a que los 6 servicios queden estables con ese tag y prueba `/health` y `/version`.
- La URL de cada ambiente aparece en la corrida (en el job del ambiente) y con `terraform output alb_url`.

### A mano con Terraform

Para crear o actualizar un ambiente sin el pipeline, con un tag que ya esté en ECR. Requiere las credenciales del día en `~/.aws` (ver Operación diaria → Al empezar). Se corre desde la raíz del repo, con `main` al día:

```bash
aws sts get-caller-identity --query Arn --output text   # sesión del lab activa
git checkout main && git pull
tag=$(git rev-parse --short HEAD)    # SHA corto: el tag que el CD publicó en ECR
bash scripts/cd/desplegar.sh dev "$tag"
```

O paso a paso:

```bash
cd infra/envs
terraform init
terraform workspace select -or-create dev
terraform plan -var-file=dev.tfvars -var "image_tag=<tag>" -out dev.tfplan
terraform apply dev.tfplan
# solo la primera vez que se crea la base:
eval "$(terraform output -raw db_init_command)"
eval "$(terraform output -raw redeploy_command)"
terraform output alb_url
```

| Ambiente | Archivo | VPC | Tareas por servicio | RDS | Logs |
| --- | --- | --- | --- | --- | --- |
| dev | `dev.tfvars` | 10.10.0.0/16 | 1 (0,25 vCPU, 512 MiB) | db.t3.micro, sin respaldos | 7 días |
| test | `test.tfvars` | 10.20.0.0/16 | 1 (0,25 vCPU, 512 MiB) | db.t3.micro, 1 día de respaldo | 14 días |
| prod | `prod.tfvars` | 10.30.0.0/16 | 2 (0,25 vCPU, 1024 MiB) | db.t3.small, 7 días de respaldo | 30 días |

En una cuenta real, prod iría con `multi_az` y `deletion_protection`; en el Learner Lab quedan apagados para poder destruir el ambiente al final del día.

---

## Rollback y rotación de credenciales

- **Rollback:** Actions → **Rollback** → elegir ambiente y tag (o `gh workflow run rollback.yml -f ambiente=dev -f tag=<tag>`). Usa el mismo despliegue que el CD con una imagen que ya está en ECR. Probado: 3 min 47 s. Ver [docs/runbooks/rollback.md](docs/runbooks/rollback.md).
- **Rotación de credenciales del admin:** versión nueva del secreto `tero/<ambiente>/admin` y reinicio del servicio `admin`; la versión anterior queda como `AWSPREVIOUS` para volver atrás. Ver [docs/runbooks/rotar-credencial.md](docs/runbooks/rotar-credencial.md).

---

## Alarmas y runbooks

Cada ambiente tiene un dashboard (`tero-<ambiente>`, link en `terraform output dashboard_url`) y tres alarmas que avisan por mail:

| Alarma | Cuándo se dispara | Runbook |
| --- | --- | --- |
| `tero-<amb>-5xx-alto` | Más de 10 respuestas 5xx de la tienda en 5 minutos | [alarma-5xx.md](docs/runbooks/alarma-5xx.md) |
| `tero-<amb>-latencia-alta` | Tiempo de respuesta p95 mayor a 1 s en 3 de los últimos 5 minutos | [alarma-latencia.md](docs/runbooks/alarma-latencia.md) |
| `tero-<amb>-cpu-alta` | CPU de algún servicio mayor a 80 % durante 10 minutos | [alarma-cpu.md](docs/runbooks/alarma-cpu.md) |

Las alarmas publican en el topic `tero-alertas`. La Lambda `tero-alert-notifier` ([src/alert-notifier](src/alert-notifier)) lo recibe y manda a `tero-notificaciones` un aviso en español, con la hora de Uruguay, qué significa y los links al dashboard, a la alarma y al runbook; cuando la alarma vuelve a OK avisa "RESUELTO". También avisa cuando el escaneo de ECR encuentra vulnerabilidades CRITICAL o HIGH en una imagen.

Los logs de los 6 servicios están en JSON en `/tero/<ambiente>/<servicio>` y se consultan juntos con la consulta guardada `tero-<ambiente>/errores` de Logs Insights.

---

## Estructura del repositorio

```text
.
├── .github/workflows/
│   ├── ci.yml               # CI: controles de cada PR (y primer paso del CD)
│   ├── cd.yml               # CD: publicar imágenes y promover dev → test → prod
│   ├── desplegar.yml        # Despliegue de un ambiente (lo usan el CD y el rollback)
│   └── rollback.yml         # Rollback manual a un tag
├── src/
│   ├── ui/  catalog/  cart/  checkout/  orders/  admin/    # los 6 microservicios (cart = servicio carts)
│   └── alert-notifier/      # Lambda de avisos (Python)
├── infra/
│   ├── shared/              # ECR, secretos del admin, alertas y Lambda (no se destruye)
│   ├── envs/                # un ambiente por workspace + dev/test/prod.tfvars
│   └── modules/             # network, data, ecs-service, observability
├── scripts/
│   ├── cd/desplegar.sh      # despliegue de un tag en un ambiente
│   └── cargar-credenciales-github.sh
├── tests/newman/            # tests de integración
├── docs/                    # documentación (índice abajo)
├── docker-compose.yml       # entorno local
├── init-db.sql              # bases y tabla del carrito
└── .env.example             # plantilla de las variables locales
```

### Índice de la documentación

| Documento | Contenido |
| --- | --- |
| [docs/evidencias.md](docs/evidencias.md) | Qué archivo o captura prueba cada punto de la letra |
| [docs/diagramas/](docs/diagramas/) | Arquitectura, pipeline y estrategia de ramas |
| [docs/adr/](docs/adr/) | Decisiones de arquitectura, una por archivo |
| [docs/informes/calidad.md](docs/informes/calidad.md) | Calidad: números antes y después, defectos y recomendaciones |
| [docs/informes/seguridad.md](docs/informes/seguridad.md) | Hallazgos de seguridad, remediaciones y excepciones justificadas |
| [docs/runbooks/](docs/runbooks/) | Rollback, rotación de credenciales y una guía por alarma |
| [docs/lecciones-aprendidas.md](docs/lecciones-aprendidas.md) | Problemas encontrados y qué se aprendió |
| [docs/uso-de-ia.md](docs/uso-de-ia.md) | Uso de IA en el proyecto y cómo se verificó |
| [docs/bitacora.md](docs/bitacora.md) | Registro de cada sesión de trabajo |
| [docs/evidencia/](docs/evidencia/) | Capturas por fase; [prs.md](docs/evidencia/prs.md) lista los PRs revisados |
