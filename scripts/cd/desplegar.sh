#!/usr/bin/env bash
# Despliega en un ambiente (dev, test o prod) las imágenes de un tag que ya está en ECR.
# Lo usan el CD (cd.yml) y el rollback (rollback.yml), y también se puede correr a mano
# desde la raíz del repo:   bash scripts/cd/desplegar.sh dev 1a2b3c4
#
# 1. Comprueba que el tag existe en los 6 repositorios de ECR.
# 2. Aplica el Terraform del ambiente con ese tag (crea el ambiente si no existe).
# 3. Si la base es nueva, corre db-init y reinicia los servicios que usan la base.
# 4. Espera a que los 6 servicios queden estables y comprueba que corren ese tag
#    (si el circuit breaker volvió a la versión anterior, el despliegue falla).
# 5. Prueba /health y /version de la tienda.
set -euo pipefail

uso="Uso: desplegar.sh <dev|test|prod> <tag de 7 caracteres>"
ambiente="${1:?$uso}"
tag="${2:?$uso}"
servicios="ui catalog carts checkout orders admin"

case "$ambiente" in dev|test|prod) ;; *) echo "$uso"; exit 1 ;; esac
[[ "$tag" =~ ^[0-9a-f]{7}$ ]] || { echo "Tag inválido: $tag. $uso"; exit 1; }

cd "$(dirname "$0")/../../infra/envs"

echo "== 1. El tag $tag tiene que estar en ECR"
for s in $servicios; do
  aws ecr describe-images --repository-name "tero-$s" --image-ids imageTag="$tag" > /dev/null \
    || { echo "No está tero-$s:$tag en ECR"; exit 1; }
  echo "   tero-$s:$tag"
done

echo "== 2. Terraform en el workspace $ambiente"
terraform init -input=false
terraform workspace select -or-create "$ambiente"

# Si la base todavía no está en el estado, este apply la crea y después hay que correr db-init.
estado=$(terraform state list 2>/dev/null || true)
base_nueva=true
if grep -qx 'module.data.aws_db_instance.this' <<< "$estado"; then
  base_nueva=false
fi

terraform plan -input=false -var-file="$ambiente.tfvars" -var "image_tag=$tag" -out "$ambiente.tfplan"
terraform apply -input=false "$ambiente.tfplan"
rm -f "$ambiente.tfplan"

cluster=$(terraform output -raw ecs_cluster)
url=$(terraform output -raw alb_url)

if [[ "$base_nueva" = true ]]; then
  echo "== 3. Base nueva: db-init crea catalogdb, cartdb y la tabla del carrito"
  tarea=$(eval "$(terraform output -raw db_init_command)")
  aws ecs wait tasks-stopped --cluster "$cluster" --tasks "$tarea"
  codigo=$(aws ecs describe-tasks --cluster "$cluster" --tasks "$tarea" \
    --query 'tasks[0].containers[0].exitCode' --output text)
  [[ "$codigo" = "0" ]] || { echo "db-init terminó con código $codigo (logs en /tero/$ambiente/db-init)"; exit 1; }
  echo "   db-init terminó bien; se reinician los servicios que usan la base"
  eval "$(terraform output -raw redeploy_command)"
else
  echo "== 3. La base ya existía: no hace falta db-init"
fi

echo "== 4. Esperando a que los servicios queden estables (hasta 10 minutos)"
# shellcheck disable=SC2086
aws ecs wait services-stable --cluster "$cluster" --services $servicios

for s in $servicios; do
  td=$(aws ecs describe-services --cluster "$cluster" --services "$s" \
    --query 'services[0].taskDefinition' --output text)
  imagen=$(aws ecs describe-task-definition --task-definition "$td" \
    --query 'taskDefinition.containerDefinitions[0].image' --output text)
  case "$imagen" in
    *":$tag") echo "   $s corre $imagen" ;;
    *) echo "$s corre $imagen y no el tag $tag: el circuit breaker volvió a la versión anterior"; exit 1 ;;
  esac
done

echo "== 5. Prueba de humo contra $url"
# Un balanceador recién creado puede tardar unos minutos en resolver por DNS.
for i in $(seq 1 30); do
  if curl -fsS "$url/health" > /dev/null 2>&1; then break; fi
  [[ "$i" = 30 ]] && { echo "La tienda no responde en $url/health"; exit 1; }
  sleep 10
done

codigo_http=$(curl -sS -o version.json -w '%{http_code}' "$url/version")
if [[ "$codigo_http" = "200" ]]; then
  grep -q "\"version\":\"$tag\"" version.json \
    || { echo "/version responde $(cat version.json) y se esperaba $tag"; rm -f version.json; exit 1; }
  echo "   /version: $(cat version.json)"
else
  echo "   Aviso: esta versión no tiene /version (HTTP $codigo_http); se comprobó solo /health"
fi
rm -f version.json

[[ -n "${GITHUB_OUTPUT:-}" ]] && echo "url=$url" >> "$GITHUB_OUTPUT"
echo "Listo: $ambiente corre $tag en $url"
