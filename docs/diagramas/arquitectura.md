# Arquitectura de Tero en AWS

Un ambiente (dev, test o prod) por workspace de Terraform, cada uno en su propia VPC. Lo compartido entre ambientes está en `infra/shared` y no se destruye.

```mermaid
flowchart TB
    usuario([Usuario]) -->|HTTP :80| alb
    adminuser([Administrador]) -->|HTTP :8081| alb

    subgraph shared["infra/shared (una vez, para los tres ambientes)"]
        ecr[("ECR<br/>6 repositorios, tags inmutables,<br/>escaneo al subir")]
        sm[("Secrets Manager<br/>tero/amb/admin")]
        sns1[SNS tero-alertas]
        eb[EventBridge<br/>tero-ecr-escaneo]
        lambda[Lambda<br/>tero-alert-notifier]
        sns2[SNS tero-notificaciones]
    end

    subgraph vpc["infra/envs: VPC del ambiente (2 zonas de disponibilidad)"]
        subgraph publicas["Subredes públicas"]
            alb["ALB público<br/>:80 tienda · :8081 admin"]
            albint["ALB interno<br/>reglas por path"]
            subgraph ecs["ECS Fargate: cluster tero-amb"]
                ui[ui]
                admin[admin]
                catalog[catalog]
                carts[carts]
                checkout[checkout]
                orders[orders]
            end
        end
        subgraph privadas["Subredes privadas"]
            rds[("RDS PostgreSQL<br/>catalogdb · cartdb · orders<br/>contraseña en Secrets Manager")]
            redis[("ElastiCache Redis")]
        end
        cw["CloudWatch<br/>logs JSON · dashboard · 3 alarmas"]
    end

    alb --> ui
    alb --> admin
    ui -->|/catalog /carts /checkout /orders| albint
    checkout -->|/orders| albint
    albint --> catalog & carts & checkout & orders
    catalog & carts & orders & admin --> rds
    checkout --> redis

    ecr -.imágenes.-> ecs
    sm -.credenciales al arrancar.-> ecs
    ecs -.logs.-> cw
    cw -->|alarma| sns1
    sns1 -->|mail crudo| mail([Mail])
    sns1 --> lambda
    ecr -->|escaneo terminado| eb --> lambda
    lambda --> sns2 -->|aviso claro| mail
```

## Notas

- **Red:** las tareas y los balanceadores van en subredes públicas, con IP pública y sin NAT Gateway (en el Learner Lab el NAT es el costo más alto). Las tareas solo reciben tráfico de los dos balanceadores; RDS y Redis van en subredes privadas y solo aceptan conexiones de las tareas.
- **Comunicación entre servicios:** por el ALB interno, con una regla por ruta para cada servicio. Es lo mismo que en local hace `docker compose` con los nombres de servicio.
- **Secretos:** ECS inyecta como variables de entorno la contraseña de RDS (la genera RDS) y las credenciales del admin (`tero/<amb>/admin`). No están en el repo ni en Terraform.
- **Ambientes:** dev `10.10.0.0/16`, test `10.20.0.0/16`, prod `10.30.0.0/16`. Prod tiene 2 tareas por servicio y RDS más grande.
- **Avisos:** las alarmas publican en `tero-alertas` (mail crudo de respaldo) y la Lambda manda un aviso en español a `tero-notificaciones`. Los escaneos de ECR llegan a la Lambda por EventBridge; solo avisa si hay CRITICAL o HIGH.
