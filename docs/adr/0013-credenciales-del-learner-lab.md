# ADR-0013: Las credenciales del Learner Lab se cargan en GitHub con un script

Fecha: 29/11/2026 · Estado: Aceptada

## Contexto

El CD necesita credenciales de AWS para publicar en ECR y aplicar Terraform. Las del Learner Lab vencen a las 4 horas y el lab no permite crear roles ni usuarios de IAM, así que no se puede configurar OIDC entre GitHub y AWS.

## Decisión

Al empezar cada sesión, después de copiar las credenciales del lab a `~/.aws/credentials`, se corre `scripts/cargar-credenciales-github.sh`, que las copia a los secrets del repo (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN`) con `gh secret set`.

## Alternativas consideradas

- **OIDC con un rol de IAM:** lo correcto, sin claves guardadas en GitHub, pero el lab no deja crear el rol.
- **Usuario de IAM con claves fijas:** el lab no lo permite, y serían claves de larga duración guardadas en GitHub.

## Consecuencias

- Las claves guardadas en GitHub vencen solas a las 4 horas.
- Si se mergea sin haberlas cargado, el CD falla en `publicar` con `ExpiredToken` (pasó el 30/11 y el 3/12). Se carga el script y se relanzan los jobs fallados con `gh run rerun <id> --failed`. El paso quedó en la operación diaria del README.
- En una cuenta real se usaría OIDC.
