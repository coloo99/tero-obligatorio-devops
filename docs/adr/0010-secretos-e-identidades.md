# ADR-0010: Secretos fuera de Terraform y LabRole como identidad

Fecha: 24/11/2026 · Estado: Aceptada (completada el 03/12/2026)

## Contexto

Los servicios necesitan la contraseña de la base y las credenciales del admin (usuario, contraseña y secreto de JWT). Cualquier valor que pase por Terraform queda guardado en el estado. El Learner Lab no deja crear roles ni usuarios de IAM: hay un único rol, `LabRole`.

## Decisión

- **La contraseña de RDS la genera y la guarda RDS** (`manage_master_user_password`). Las tareas la reciben como referencia de Secrets Manager (`ARN:password::`); ECS la inyecta al arrancar.
- **Los secretos del admin (`tero/<amb>/admin`) se crean vacíos en `infra/shared`** y el valor se carga con la CLI. Para rotarlos se usa `put-secret-value` y se reinicia el servicio (runbook `rotar-credencial.md`); la versión anterior queda como `AWSPREVIOUS`.
- **`LabRole` como rol de ejecución y de tarea en ECS, y como rol de la Lambda.**

## Alternativas consideradas

- **Generar la contraseña con `random_password` o escribirla en el tfvars:** quedaría en el estado o en el repo.
- **Cargar el valor del admin desde Terraform:** quedaría en el estado.
- **Un rol por servicio con permisos mínimos** (cada uno con acceso solo a sus secretos, y la Lambda solo con `sns:Publish` y logs): el lab no lo permite.

## Consecuencias

- Ninguna contraseña está en el repo ni en el estado (verificado el 28/11: 0 apariciones en el estado). RDS además rota la suya.
- Los secretos del admin se cargan una vez por ambiente y no se pierden con el destroy diario.
- `LabRole` tiene más permisos de los necesarios. En una cuenta real, cada servicio y la Lambda tendrían su propio rol con lo mínimo.
