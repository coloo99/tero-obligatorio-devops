# ADR-0006: Estado de Terraform en S3, separado en shared y envs, un workspace por ambiente

Fecha: 19/11/2026 · Estado: Aceptada (completada el 24/11/2026)

## Contexto

La infraestructura de los tres ambientes (dev, test y prod) se maneja con Terraform. En el Learner Lab cada ambiente se destruye al final del día para no gastar saldo, pero hay cosas que no se pueden perder: las imágenes de ECR y los secretos del admin. El estado tiene que estar en un lugar compartido, con bloqueo, y no se puede crear con el mismo Terraform que lo usa.

## Decisión

- **Bucket de S3 creado a mano, una sola vez,** con versionado, sin acceso público y cifrado. Es el único recurso fuera de Terraform. El bloqueo usa `use_lockfile` (un archivo `.tflock` en el mismo bucket).
- **Dos estados:** `infra/shared` (ECR, secretos del admin, alertas y la Lambda) e `infra/envs` (todo lo de un ambiente). Shared no se destruye.
- **Un workspace por ambiente en `infra/envs`:** el mismo backend guarda cada estado en `envs/<workspace>/tero.tfstate`.
- **Un archivo `tfvars` por ambiente** con lo que cambia (rango de la VPC, tareas, tamaños, respaldos, retención de logs) y una guarda (`terraform_data` con `precondition`) que frena el plan si el workspace no coincide con el ambiente del tfvars.

## Alternativas consideradas

- **Crear el bucket con Terraform:** tiene que existir antes del primer `terraform init` (el problema del huevo y la gallina).
- **Bloqueo con DynamoDB:** desde Terraform 1.10 no hace falta; sería un recurso más.
- **Todo en un solo estado por ambiente:** el destroy diario de Dev borraría ECR y los secretos.
- **Un archivo de backend por ambiente:** más archivos para lo mismo que hacen los workspaces (visto en el lab T05).
- **Variables sueltas en la línea de comandos:** lo que cambia entre ambientes no quedaría escrito ni versionado.

## Consecuencias

- Dev se puede destruir y volver a crear cada día sin perder imágenes ni secretos.
- No se puede aplicar por error el tfvars de prod sobre el workspace de dev.
- Un error en el bucket afecta a todos los ambientes; el versionado permite volver a un estado anterior.
