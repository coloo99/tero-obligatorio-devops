# ADR-0009: Tareas en subredes públicas sin NAT Gateway, con la salida limitada

Fecha: 24/11/2026 · Estado: Aceptada (completada el 25/11/2026)

## Contexto

Las tareas de ECS tienen que llegar a ECR, Secrets Manager y CloudWatch Logs. Lo habitual es ponerlas en subredes privadas con un NAT Gateway o con VPC endpoints, pero un NAT Gateway cuesta unos 0,045 dólares por hora más el tráfico y el saldo del Learner Lab es de 50 dólares para todo el proyecto. El Learner Lab tampoco permite registrar un dominio ni validar un certificado de ACM.

## Decisión

- **Tareas de ECS y balanceadores en subredes públicas,** con IP pública y sin NAT Gateway. **RDS y Redis en subredes privadas.**
- El grupo de seguridad de las tareas **solo acepta tráfico de los dos ALB.**
- **Salida de las tareas limitada** a HTTPS hacia internet (para ECR, Secrets Manager y CloudWatch) y a los puertos 80, 5432 y 6379 dentro de la VPC (ALB interno, PostgreSQL y Redis). Excepción AWS-0104 justificada en `seguridad.md`.
- **ALB público solo con HTTP** (puertos 80 y 8081). Excepción AWS-0054 justificada en `seguridad.md`.

## Alternativas consideradas

- **Tareas en subredes privadas con NAT Gateway:** lo correcto en una cuenta real, pero el costo se come el saldo del lab.
- **VPC endpoints:** también se pagan por hora y por zona; se descartaron por costo.
- **Salida abierta a todo:** deja abiertos puertos que no se usan.
- **HTTPS con un certificado de ACM:** imposible sin dominio en el Learner Lab.

## Consecuencias

- Las tareas tienen IP pública, pero nadie puede llegar a ellas salvo los balanceadores.
- Tráfico sin cifrar entre el usuario y el ALB. En una cuenta real: subredes privadas con NAT o VPC endpoints, y HTTPS con ACM en el ALB, redirigiendo el 80 al 443.
