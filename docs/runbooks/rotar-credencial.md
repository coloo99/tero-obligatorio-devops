# Runbook: rotar la credencial del admin

Cambia la contraseña del panel de administración y el secreto con el que firma las sesiones (JWT) en un ambiente. La clave vieja deja de funcionar y las sesiones abiertas se cierran.

## Dónde vive la credencial

- Un secreto de Secrets Manager por ambiente: `tero/dev/admin`, `tero/test/admin` y `tero/prod/admin`.
- Terraform (`infra/shared`) crea el secreto vacío. El valor se carga a mano y nunca pasa por Terraform ni por el repo.
- El valor es un JSON con `ADMIN_USERNAME`, `ADMIN_PASSWORD` y `ADMIN_JWT_SECRET`. ECS lo inyecta como variables de entorno al arrancar la tarea del servicio `admin`.

Como ECS lee el secreto al arrancar la tarea, cambiar el valor no alcanza: hay que forzar un despliegue nuevo del servicio.

## Cuándo usarlo

- Cada cierto tiempo, como rutina.
- Si la clave pudo quedar expuesta: una captura, un log, alguien que ya no tiene que tener acceso.
- Si se sospecha que alguien robó una sesión: cambiar el secreto del JWT invalida todas las sesiones.

## Requisitos

- El Learner Lab prendido y las credenciales en `~/.aws/credentials` (`aws sts get-caller-identity` tiene que responder).
- El ambiente prendido (el clúster `tero-<ambiente>` existe).
- Git Bash, en la raíz del repo.

## Pasos

Ejemplo con Dev. Para otro ambiente, cambiar `dev` en `amb=dev`.

```bash
cd /c/devops/tero-devops
amb=dev
usuario=admin
clave=$(openssl rand -base64 18)
jwt=$(openssl rand -base64 32)
printf '{"ADMIN_USERNAME":"%s","ADMIN_PASSWORD":"%s","ADMIN_JWT_SECRET":"%s"}' "$usuario" "$clave" "$jwt" > secreto.json
aws secretsmanager put-secret-value --secret-id "tero/$amb/admin" --secret-string file://secreto.json --query VersionStages
rm secreto.json
aws ecs update-service --cluster "tero-$amb" --service admin --force-new-deployment --query 'service.serviceName' --output text
aws ecs wait services-stable --cluster "tero-$amb" --services admin
aws secretsmanager list-secret-version-ids --secret-id "tero/$amb/admin" \
  --query 'Versions[].[VersionStages[0],CreatedDate]' --output table
echo "Clave nueva: $clave"
```

Qué hace cada parte:

1. `openssl rand` genera una clave y un secreto de JWT al azar.
2. El JSON se escribe en un archivo temporal y se borra enseguida, para que los valores no queden en el historial de la terminal.
3. `put-secret-value` guarda la versión nueva como `AWSCURRENT`. La anterior pasa a `AWSPREVIOUS`.
4. `--force-new-deployment` levanta tareas nuevas del `admin`, que leen el valor nuevo. El `wait` tarda unos 2 minutos.
5. La tabla muestra las dos versiones con su fecha.

Guardar la clave nueva en un gestor de contraseñas. No va en el repo, ni en capturas, ni en la bitácora.

## Comprobar

URL del panel:

```bash
cd infra/envs
terraform workspace select dev
terraform output -raw admin_url; echo
cd ../..
```

En el navegador, con usuario `admin`:

- La clave vieja tiene que dar "Usuario o contraseña incorrectos".
- La nueva tiene que entrar a la lista de Productos.

Si una sesión estaba abierta antes de rotar, tiene que pedir login de nuevo.

## Volver a la clave anterior

Si el servicio no arranca con el valor nuevo, se puede volver a la versión anterior, que Secrets Manager conserva como `AWSPREVIOUS`:

```bash
amb=dev
actual=$(aws secretsmanager list-secret-version-ids --secret-id "tero/$amb/admin" \
  --query "Versions[?contains(VersionStages, 'AWSCURRENT')].VersionId" --output text)
anterior=$(aws secretsmanager list-secret-version-ids --secret-id "tero/$amb/admin" \
  --query "Versions[?contains(VersionStages, 'AWSPREVIOUS')].VersionId" --output text)
aws secretsmanager update-secret-version-stage --secret-id "tero/$amb/admin" \
  --version-stage AWSCURRENT --move-to-version-id "$anterior" --remove-from-version-id "$actual"
aws ecs update-service --cluster "tero-$amb" --service admin --force-new-deployment --query 'service.serviceName' --output text
aws ecs wait services-stable --cluster "tero-$amb" --services admin
```

## Prueba realizada (30/11/2026)

| Dato | Valor |
| --- | --- |
| Ambiente | Dev |
| Versión nueva (`AWSCURRENT`) | creada el 30/11/2026 a las 18:04 |
| Versión anterior (`AWSPREVIOUS`) | del 27/11/2026 |
| Reinicio del servicio `admin` | unos 2 minutos |
| Resultado | la clave vieja fue rechazada y la nueva entró al panel |

Evidencia: `docs/evidencia/fase-4/09-rotacion-falla.png`, `09b-rotacion-ok.png` y `09c-rotacion-versiones.png`.
