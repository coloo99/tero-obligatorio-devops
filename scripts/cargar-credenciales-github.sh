#!/usr/bin/env bash
# Copia las credenciales del Learner Lab (perfil default de ~/.aws/credentials) a los
# secrets del repo, para que el CD pueda usar AWS. Las credenciales del lab vencen a las
# 4 horas: hay que correrlo en cada sesión, después de pegar las nuevas en ~/.aws/credentials.
#   bash scripts/cargar-credenciales-github.sh
set -euo pipefail

archivo="${AWS_SHARED_CREDENTIALS_FILE:-$HOME/.aws/credentials}"

leer() {
  awk -F' *= *' -v clave="$1" '
    /^\[/ { en_default = ($0 == "[default]") }
    en_default && $1 == clave { print $2 }
  ' "$archivo" | tr -d '\r'
}

for clave in aws_access_key_id aws_secret_access_key aws_session_token; do
  valor=$(leer "$clave")
  [[ -n "$valor" ]] || { echo "Falta $clave en $archivo"; exit 1; }
  printf '%s' "$valor" | gh secret set "$(printf '%s' "$clave" | tr '[:lower:]' '[:upper:]')"
done

echo "Credenciales cargadas. Cuenta del lab:"
aws sts get-caller-identity --query Arn --output text
