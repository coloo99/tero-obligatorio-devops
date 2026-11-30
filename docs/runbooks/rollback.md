# Runbook: rollback de una versión

Vuelve a desplegar en un ambiente (Dev, Test o Prod) una versión anterior que sigue en ECR. No se reconstruye nada: se despliegan las mismas imágenes que ya pasaron por el pipeline.

## Cuándo usarlo

- Una versión nueva llegó a un ambiente y rompe algo (errores en la tienda, `/health` falla, tests de Newman en rojo).
- Hay que volver rápido a la última versión que andaba, mientras se arregla el código en una rama.

Si el despliegue falló en el pipeline, normalmente no hace falta: el circuit breaker de ECS vuelve solo a la versión anterior y el job falla (paso 4 de `scripts/cd/desplegar.sh`).

## Requisitos

- El Learner Lab prendido y las credenciales cargadas en los secrets del repo:

  ```bash
  aws sts get-caller-identity --query Arn --output text
  bash scripts/cargar-credenciales-github.sh
  gh secret list
  ```

  Las tres `AWS_*` tienen que tener la hora de recién. Si no, el job falla con `ExpiredToken` (exit code 254).
- El tag a restaurar tiene que estar en los 6 repositorios de ECR. ECR guarda las últimas 20 imágenes de cada servicio.
- No puede haber otra corrida del CD en curso o esperando aprobación: el CD y el rollback comparten el grupo de concurrencia `cd`, y el rollback espera detrás. Si hay una corrida esperando aprobación, se rechaza primero (Review deployments → Reject).

## 1. Elegir el tag

El tag es el SHA corto (7 caracteres) del commit de `main` que se quiere volver a desplegar.

Ver qué versión corre ahora el ambiente:

```bash
cd infra/envs
terraform workspace select dev   # o test, prod
curl -s "$(terraform output -raw alb_url)/version"
cd ../..
```

Ver las versiones anteriores de `main` y comprobar que el tag está en ECR:

```bash
git log --oneline --first-parent main -10
tag=491d557
for s in ui catalog carts checkout orders admin; do
  aws ecr describe-images --repository-name "tero-$s" --image-ids imageTag="$tag" \
    --query 'imageDetails[0].imageTags[0]' --output text
done
```

Las 6 líneas tienen que mostrar el tag. Si alguna da `ImageNotFoundException`, ese tag no se puede restaurar.

## 2. Correr el rollback

GitHub → **Actions** → **Rollback** → **Run workflow**:

- Use workflow from: `main`
- Ambiente: `dev`, `test` o `prod`
- Tag: el SHA corto elegido

O desde la terminal:

```bash
gh workflow run rollback.yml -f ambiente=dev -f tag=491d557
gh run watch
```

En Test y Prod el job queda esperando la aprobación de la cuenta revisora (Review deployments → Approve and deploy), igual que en el CD.

El workflow llama a `desplegar.yml`, el mismo que usa el CD, que corre `scripts/cd/desplegar.sh`:

1. Comprueba que el tag está en los 6 repositorios de ECR.
2. Aplica el Terraform del ambiente con ese tag. Solo cambian las task definitions y los servicios de ECS.
3. Si la base es nueva, corre db-init (en un rollback la base ya existe y se saltea).
4. Espera a que los 6 servicios queden estables y comprueba que corren ese tag.
5. Prueba `/health` y `/version`.

## 3. Comprobar

```bash
cd infra/envs
terraform workspace select dev
curl -s "$(terraform output -raw alb_url)/version"
cd ../..
```

Tiene que mostrar `{"version":"<tag>"}`. Abrir la tienda en el navegador y revisar lo que había fallado.

En la corrida, el SHA que aparece al lado de `main` es la versión del workflow que se ejecutó, no la desplegada. La desplegada es el input `tag`.

## 4. Después del rollback

- El ambiente queda con la versión vieja hasta el próximo merge a `main`, que vuelve a desplegar lo último. El arreglo se hace en una rama `fix/*` con su PR.
- Anotar en `docs/bitacora.md`: fecha, ambiente, tag de origen y de destino, motivo y duración.

## Prueba realizada (30/11/2026)

| Dato | Valor |
| --- | --- |
| Ambiente | Dev |
| Versión con el cambio (B) | `1c907f2` (texto del pie de la tienda, PR #51) |
| Versión restaurada (A) | `491d557` (merge del PR #49) |
| Duración | 3 min 47 s el job, 3 min 53 s la corrida |
| Resultado | `/version` pasó de `1c907f2` a `491d557` y el pie volvió al texto anterior |

Evidencia: `docs/evidencia/fase-4/08-rollback.png` y `docs/evidencia/fase-4/08b-version-rollback.png`.
