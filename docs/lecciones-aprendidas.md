# Lecciones aprendidas

Salen de la columna "Problema encontrado y cómo se resolvió" de la [bitácora](bitacora.md). Se agrupan por tema; cada una dice qué pasó y qué se haría distinto.

## Seguridad y cadena de suministro

**Un tag de una action no es una versión fija.** La versión 0.28.0 de `trivy-action` desapareció de un día para otro: después del ataque de marzo de 2026 (CVE-2026-33634) se borraron los tags que habían sido reescritos para robar credenciales. Desde entonces todas las actions de terceros se fijan por SHA de commit (ADR-0004). Lo que corre en el pipeline también es código de terceros y hay que tratarlo así.

**Las vulnerabilidades aparecen aunque el código no cambie.** En el PR #53 (Fase 5) Trivy frenó tres imágenes por CVE publicadas después de la Fase 4, en busybox, OpenSSL y cross-spawn. Se corrigieron con `apk upgrade` y una `resolution` en el mismo PR. El escaneo tiene que correr en cada PR, no solo cuando cambian las dependencias, y hay que contar con tiempo para arreglar cosas que no estaban en el plan del día.

**Corregir es mejor que aceptar, cuando se puede.** Trivy encontró 159 vulnerabilidades altas y críticas en el primer escaneo y se arreglaron todas actualizando, sin excepciones. Los 10 issues de seguridad de SonarCloud se corrigieron en código (PR #46). Solo se aceptaron los hallazgos que dependen de límites del Learner Lab (HTTP sin certificado, sin NAT, topics sin KMS), cada uno con su justificación en `seguridad.md`. Una excepción sin justificación escrita es una vulnerabilidad escondida.

**Los falsos positivos se excluyen uno por uno.** Gitleaks marcó la `projectKey` de SonarCloud y una clave pública dentro del binario de Yarn. Se excluyeron por fingerprint en `.gitleaksignore`, no por archivo ni por regla, para que un secreto real en esos mismos archivos se siga detectando.

**Un script de prueba también es código.** SonarCloud marcó un path traversal en `probar.py`, un script que solo se usa en local. Igual se corrigió: el arreglo era simple y el script queda en un repo público.

## Credenciales y el Learner Lab

**Las credenciales del lab vencen y hay dos copias.** Dos veces (30/11 y 3/12) el CD falló en `publicar` con `ExpiredToken`: las credenciales estaban cargadas en la PC, pero no en los secrets del repo. Quedó como paso fijo cargarlas en GitHub antes de cada merge (ADR-0013), y la falla se resuelve en minutos con `gh run rerun --failed`.

**Hay que revisar la cuenta entera, no solo lo del proyecto.** El saldo subió sin nada del proyecto prendido: era un cluster de EKS de un laboratorio anterior que nunca se apagó. Desde entonces, al empezar y al terminar cada sesión se corren 7 comandos que tienen que dar vacío (instancias, NAT, balanceadores, RDS, ECS, EKS y ElastiCache), y el saldo se anota en la bitácora.

**Un valor de ejemplo no es un secreto.** El secreto del admin se cargó una vez con los valores de ejemplo del plan. Se volvió a cargar con valores generados al azar y el plan pasó a tener un bloque sin valores para completar. Los runbooks generan las claves con `openssl rand` y las escriben en un archivo temporal que se borra enseguida.

## Terraform y AWS

**Una contraseña generada puede romper el código.** Después de `db-init`, catalog fallaba con `failed SASL auth` mientras carts y orders entraban con la misma contraseña. La causa estaba en la librería go-envconfig v0.1.1, que expande el `$` dentro de los valores, y la contraseña generada por RDS lo tenía. Se diagnosticó sin mostrar la contraseña y se corrigió en 4 líneas de código (ADR-0008). Cuando un servicio falla y los demás no con el mismo dato, la diferencia está en cómo ese servicio lee el dato.

**El circuit breaker protege, pero hay que mirarlo.** En ese mismo caso, ECS cortó el despliegue de catalog y lo marcó como FAILED en vez de dejarlo reiniciando para siempre. Por eso `desplegar.sh` comprueba que los 6 servicios corran el tag esperado: si el circuit breaker volvió a la versión anterior, el despliegue falla en el pipeline y no pasa desapercibido.

**Lo compartido no puede vivir con lo que se destruye.** Separar `infra/shared` de `infra/envs` (ADR-0006) permitió destruir Dev cada día sin perder imágenes, secretos ni suscripciones de mail.

**Para validar Terraform sin AWS, el backend estorba.** `terraform init -backend=false` seguía fallando si la carpeta `.terraform` ya tenía el backend de S3 configurado. Se resolvió con `TF_DATA_DIR` apuntando a una carpeta temporal.

**La consola cambia y la CLI no.** La consola de RDS dejó de mostrar "Publicly accessible", y la de CloudWatch en español cambió "Logs Insights" por "Análisis de registros". Para la evidencia se sumaron los mismos datos por CLI, que no depende del diseño de la consola.

**Lo que parece sobrante a veces lo administra AWS.** Las dos IP elásticas del panel de EC2 eran las del balanceador público, una por zona. Antes de borrar algo a mano hay que ver quién lo creó.

## Pipeline y GitHub

**GitHub solo ofrece como check requerido uno que ya corrió.** Para sumar `iac` a la protección de `main` hubo que lanzar el CI a mano (`workflow_dispatch`) en la rama.

**La web de Environments no guardaba el revisor.** Las reglas de `test` y `prod` se cargaron por la API (`gh api`) y se verificó que quedaran el revisor, Prevent self-review y el bypass desactivado. Una configuración de seguridad hay que comprobarla después de guardarla.

**Un push después de aprobar anula la aprobación.** La protección descarta las aprobaciones viejas: las capturas y los documentos se suben antes de pedir la revisión, o se vuelve a aprobar.

**Una corrida esperando aprobación bloquea el rollback.** El CD y el rollback comparten el grupo de concurrencia `cd`. Si el CD está esperando la aprobación de Test, el rollback queda en cola: primero se rechaza ese pase. Quedó en el runbook de rollback.

**No todo error rojo es del proyecto.** Un 429 de `mirror.gcr.io` al bajar la base de Trivy y un incidente de GitHub Actions (2/12) frenaron corridas sin que el código tuviera nada mal. Antes de cambiar código hay que leer el log y, si hace falta, githubstatus.com; muchas veces alcanza con relanzar el job.

**Un CD que parece colgado puede estar esperando una aprobación.** El 5/12 la corrida del PR #58 quedó una hora con el job de Test en curso: estaba esperando la aprobación del ambiente, y `gh run view` lo muestra igual que un job corriendo. Se confirma con `gh api .../runs/<id>/pending_deployments` y se aprueba desde la cuenta revisora.

## Organización del trabajo

**Anotar en el momento ahorra la fase de documentación.** Las decisiones, los hallazgos y la bitácora se escribieron el mismo día en que pasaron. Los ADRs, los informes y estas lecciones salieron de ahí, con fechas y números reales.

**Revisar el plan antes de ejecutarlo.** Varias veces el paso del plan tenía un error (un comando que no cerraba el PR, un job comprometido que no figuraba en ninguna fase, comentarios que no coincidían con el código). Se corrigió el plan en el momento para que el error no se repitiera.

**Seguir el README desde cero encuentra lo que el autor no ve.** En el ensayo del 5/12, con un clon nuevo y solo el README, aparecieron 4 problemas que no se notaban al escribirlo: faltaba cómo generar el secreto del admin, `docker compose up` sin `-d` dejaba la terminal ocupada y no se podía correr Newman, no decía de dónde sale el tag para desplegar a mano y la operación diaria estaba después del despliegue.

**Las tarjetas del tablero se mueven con el trabajo, no al final.** Tres tarjetas quedaron en Todo con el trabajo hecho. Desde entonces cada PR cierra su tarjeta con `Closes #N`.
