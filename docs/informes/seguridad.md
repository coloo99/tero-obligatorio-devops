# Informe de seguridad

Registro de los hallazgos de las herramientas del pipeline de CI (Gitleaks, Semgrep, Trivy) y de los problemas de seguridad del propio pipeline. Cada hallazgo se corrige o se justifica por escrito; ninguno se ignora sin registro.

## Resumen

**Controles en el pipeline** (cada uno es un check requerido para mergear a `main`):

| Control | Herramienta | Qué revisa | Bloquea |
| --- | --- | --- | --- |
| secretos | Gitleaks | Código y todo el historial de Git | Cualquier secreto |
| sast | Semgrep (p/default) | Código de los 6 servicios | Hallazgos de nivel ERROR |
| sca | Trivy fs | Dependencias de los 6 servicios | CRITICAL y HIGH |
| imagenes (6) | Trivy image | Cada imagen construida, sistema operativo y librerías | CRITICAL y HIGH |
| iac | Trivy config | Terraform de `infra/` | CRITICAL y HIGH |
| calidad | SonarCloud | Código, Dockerfiles, workflows y Terraform | Quality gate (nota A en seguridad del código nuevo) |

Además, ECR escanea cada imagen al subirla y la Lambda `tero-alert-notifier` avisa por mail si encuentra CRITICAL o HIGH.

**Resultado:** todas las vulnerabilidades de dependencias e imágenes se corrigieron (159 en el primer escaneo del 22/11, 3 nuevas el 2/12); no hay ninguna excepción en `.trivyignore`. Los issues de seguridad de SonarCloud en el código se corrigieron (10 en el PR #46, 1 en el PR #55).

**Excepciones vigentes**, todas de infraestructura y por límites del Learner Lab:

| Regla | Recurso | Motivo | En una cuenta real |
| --- | --- | --- | --- |
| AWS-0053 | Balanceador público | Es la entrada de la tienda y del admin | Se mantiene; se puede sumar un WAF |
| AWS-0054 y SonarCloud | Listeners HTTP de los dos balanceadores | Sin dominio ni certificado de ACM | HTTPS con ACM, el 80 redirige al 443 |
| AWS-0104 | Salida HTTPS de las tareas a internet | Sin NAT ni VPC endpoints, por costo | Tareas privadas con NAT o VPC endpoints |
| SonarCloud | Balanceadores sin access logs | Necesita un bucket con política para ELB | Access logs en S3 con retención |
| AWS-0095 y `terraform:S6327` | Topics `tero-alertas` y `tero-notificaciones` sin cifrado | Con `aws/sns` CloudWatch no publica; los avisos no traen datos de Tero | Clave propia de KMS con permiso para CloudWatch |

Cada excepción tiene su `#trivy:ignore:<regla>` junto al recurso o está aceptada en SonarCloud con comentario, y su detalle en las tablas de abajo.

## Primera corrida (22/11/2026)

Corrida 44976990801 del PR #44. Resultado por job:

| Job | Herramienta | Resultado |
| --- | --- | --- |
| secretos | Gitleaks 8.21.2 | Falló: 2 hallazgos |
| sast | Semgrep (p/default, ERROR) | Pasó: sin hallazgos |
| sca | Trivy fs | No llegó a escanear: la action no existe en la versión indicada |
| calidad | SonarCloud | Falló: quality gate no aprobado |
| test | docker compose + Newman | Pasó |
| imagenes (6) | docker build + Trivy image | No llegaron a escanear: misma causa que sca |

## Hallazgos

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 22/11/2026 | Gitleaks | generic-api-key en `sonar-project.properties`, línea 3 | Falso positivo | Configuración | Es `sonar.projectKey`, el identificador público del proyecto, no una credencial. Excepción por fingerprint en `.gitleaksignore` | Resuelto |
| 22/11/2026 | Gitleaks | generic-api-key en `src/checkout/.yarn/releases/yarn-4.11.0.cjs`, línea 583 | Falso positivo | checkout | Clave pública de búsqueda (Algolia) incluida en el binario oficial de Yarn; código de terceros. Excepción por fingerprint en `.gitleaksignore` | Resuelto |
| 22/11/2026 | GitHub Actions | `aquasecurity/trivy-action@0.28.0` no se puede resolver: los tags viejos se eliminaron tras el ataque de cadena de suministro de marzo de 2026 (CVE-2026-33634) | Alta | Pipeline | Actualizar a v0.36.0 fijada por SHA de commit, para que un tag reescrito no cambie el código que corre | Resuelto |
| 22/11/2026 | GitHub Actions | `SonarSource/sonarqube-scan-action@v5` sin soporte y con una vulnerabilidad avisada por el propio job | Media | Pipeline | Actualizar a v8.5.0 fijada por SHA de commit | Resuelto |

## Tercera corrida (22/11/2026): primer escaneo de Trivy

Corrida #3 del PR #44, ya con las actions corregidas. Gitleaks, Semgrep, SonarCloud y Newman pasan. Trivy (modo fs y modo imagen) encuentra vulnerabilidades CRITICAL y HIGH en todos los servicios: 159 combinaciones de paquete, CVE y servicio. Se agrupan por paquete; el detalle completo queda en los logs de la corrida.

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 22/11/2026 | Trivy fs e imagen | Biblioteca estándar de Go 1.24 (`stdlib`): 23 CVE, entre ellos CVE-2026-25679 y CVE-2026-33818 | CRITICAL/HIGH | catalog, orders | Compilar con Go 1.27 (`golang:1.27-alpine`), que trae la biblioteca estándar parchada | Resuelto |
| 22/11/2026 | Trivy fs e imagen | Módulos de Go: `pgx/v5` (CVE-2026-33815, CRITICAL), `grpc` (CVE-2026-33186, CRITICAL), `x/crypto`, `x/net`, `x/text`, `otel`, `otel/sdk`, `klauspost/compress` | CRITICAL/HIGH | catalog, orders | Actualizar los módulos a la última versión compatible (`go get -u` y `go mod tidy`) | Resuelto |
| 22/11/2026 | Trivy fs e imagen | Dependencias de NestJS: `proxy-addr` (CVE-2026-90711, CRITICAL), `body-parser`, `multer` (8 CVE), `path-to-regexp`, `lodash`, `js-yaml`, `glob`, `minimatch`, `brace-expansion` | CRITICAL/HIGH | checkout | NestJS a la última 11.x y dependencias transitivas a versiones parchadas en `yarn.lock` (`yarn up` y `yarn up -R`). Se descartó NestJS 12 por ser un cambio de versión mayor | Resuelto |
| 22/11/2026 | Trivy imagen | npm incluido en `node:22-alpine`: `brace-expansion`, `ip-address`, `pacote`, `picomatch` (CVE-2026-33671), `sigstore` | HIGH | ui, admin, checkout | La imagen final no necesita npm, npx, yarn ni corepack para ejecutar la app: se borran en el Dockerfile | Resuelto |
| 22/11/2026 | Trivy imagen | `starlette` 0.38.6 (CVE-2024-47874 y 2 más) | HIGH | carts | FastAPI 0.165.0 (con Starlette 1.10) y resto de dependencias actualizadas en `requirements.txt`; probado con el flujo del carrito | Resuelto |
| 22/11/2026 | Trivy imagen | Paquetes de Debian 13 de `python:3.12-slim`: `util-linux` y sus bibliotecas, `ncurses`, `sqlite`, `openssl`, `systemd`, `perl`, `acl`, `zlib` (13 CVE, casi todos sin parche publicado) | HIGH | carts | Cambio de imagen base a `python:3.12-alpine` (igual que los servicios Node y Go) con `apk upgrade`: la imagen no incluye esos paquetes y no hace falta justificar CVE sin parche | Resuelto |

## Prueba de control: Gitleaks bloquea un secreto (22/11/2026)

Para comprobar que el control funciona, se abrió un PR de prueba (rama `test/secreto-falso`) con una clave privada RSA inventada en `prueba-secreto.txt`. El job `secretos` falló con `RuleID: private-key` y `leaks found: 1`; el resto de los jobs pasó. Gitleaks muestra el secreto como `REDACTED`, así que tampoco queda expuesto en los logs. El PR se cerró sin mergear y la rama se borró: el archivo nunca llegó a `main`.

Evidencia: `docs/evidencia/fase-2/07-gitleaks-bloquea.png`.

## Escaneo del Terraform (25/11/2026)

Primera corrida del job `iac` (corrida 45717315434, lanzada a mano en la rama `feature/terraform`): Trivy 0.70.0 en modo config sobre `infra/`, bloqueando HIGH y CRITICAL. Encontró 5 hallazgos, todos en `infra/envs/main.tf`; `infra/shared` y los módulos, sin hallazgos. La salida completa está en `docs/evidencia/fase-3/iac-trivy-antes.txt`.

Uno se corrigió en parte y los demás son decisiones de diseño impuestas por el Learner Lab. Cada excepción lleva un comentario `#trivy:ignore:<ID>` en la línea anterior al recurso, con el motivo.

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 25/11/2026 | Trivy config | AWS-0053: balanceador expuesto a internet (`aws_lb.public`) | HIGH | Infraestructura | Es la entrada de la tienda (puerto 80) y del admin (8081): tiene que ser público. Su security group solo deja salir hacia el 8080 de las tareas, y el balanceador interno sí es interno. Excepción con `#trivy:ignore:AWS-0053` | Aceptado |
| 25/11/2026 | Trivy config | AWS-0054: listeners HTTP sin TLS en el balanceador público (puertos 80 y 8081) | CRITICAL | Infraestructura | HTTPS necesita un certificado de ACM y un dominio para validarlo, y el Learner Lab no permite ninguno de los dos. En una cuenta real: listener 443 con certificado de ACM y el 80 redirigiendo al 443. Excepción con `#trivy:ignore:AWS-0054` | Aceptado |
| 25/11/2026 | Trivy config | AWS-0054: listener HTTP sin TLS en el balanceador interno | CRITICAL | Infraestructura | Tráfico entre servicios que no sale de la VPC: el balanceador es interno (solo IP privadas) y solo acepta conexiones de las tareas. Mismo límite del certificado. Excepción con `#trivy:ignore:AWS-0054` | Aceptado |
| 25/11/2026 | Trivy config | AWS-0104: salida sin restricciones desde las tareas de ECS (todo el tráfico a `0.0.0.0/0`) | CRITICAL | Infraestructura | Corregido en parte: la salida pasó a ser solo HTTPS (443) hacia internet, más 80, 5432 y 6379 dentro de la VPC (ALB interno, PostgreSQL y Redis). El 443 a internet queda porque, sin NAT ni VPC endpoints (descartados por costo), ECR, Secrets Manager y CloudWatch Logs se alcanzan por sus IP públicas, que no son fijas. En una cuenta real: VPC endpoints y salida solo hacia ellos. Excepción con `#trivy:ignore:AWS-0104` | Corregido en parte y aceptado |

## Análisis de SonarCloud del Terraform (PR #48, 28/11/2026)

SonarCloud también analiza `infra/` y en el PR de la Fase 3 marcó 4 issues de seguridad en `infra/envs/main.tf`, que bajaron la nota de seguridad del código nuevo a C y frenaron el quality gate. Dos repiten la excepción de HTTP que ya había marcado Trivy; los otros dos (falta de access logs en los balanceadores) son nuevos, porque Trivy no los revisa con las reglas que usa el pipeline. Los 4 se marcaron como aceptados en SonarCloud con la misma justificación que esta tabla, y el quality gate pasó (captura `docs/evidencia/fase-3/09b-sonar-issues-aceptados.png` y `09c-sonar-gate-pr48.png`).

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 28/11/2026 | SonarCloud | Balanceador público sin access logs (`aws_lb.public`, línea 153) | Media | Infraestructura | Los access logs necesitan un bucket S3 con una política para la cuenta de Elastic Load Balancing de la región. El tráfico se sigue con los logs de cada servicio en CloudWatch y las métricas del balanceador. En una cuenta real se habilitarían, con un bucket con retención | Aceptado |
| 28/11/2026 | SonarCloud | Balanceador interno sin access logs (`aws_lb.internal`, línea 183) | Media | Infraestructura | Mismo motivo que el anterior | Aceptado |
| 28/11/2026 | SonarCloud | Tráfico sin cifrar en los listeners del balanceador público (línea 171) | Baja | Infraestructura | Misma excepción que Trivy AWS-0054: sin dominio ni certificado de ACM en el Learner Lab | Aceptado |
| 28/11/2026 | SonarCloud | Tráfico sin cifrar en el listener del balanceador interno (línea 199) | Baja | Infraestructura | Misma excepción que Trivy AWS-0054; el tráfico no sale de la VPC | Aceptado |

## Vulnerabilidades nuevas en las imágenes de Node (PR #53, 02/12/2026)

El PR de la Fase 5 no cambiaba dependencias, pero Trivy frenó `sca` y las imágenes de ui, admin y checkout por vulnerabilidades publicadas después de la Fase 4. Es el escaneo funcionando como se espera: bloquea lo nuevo aunque el código no cambie.

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 02/12/2026 | Trivy image | CVE-2026-140044 en busybox y ssl_client 1.37.0-r31 (imagen base `node:22-alpine`) | HIGH | admin, checkout, ui | `apk upgrade --no-cache` en la imagen final de los tres Dockerfiles: sube a 1.37.0-r32. Mismo criterio que ya usaba carts | Corregido |
| 02/12/2026 | Trivy image | CVE-2026-107494 y CVE-2026-124709 en libcrypto3 y libssl3 3.5.9-r0 (OpenSSL) | HIGH | admin, checkout, ui | El mismo `apk upgrade`: sube a 3.5.10-r0 | Corregido |
| 02/12/2026 | Trivy fs e image | CVE-2026-137199 en cross-spawn 7.0.6 (dependencia indirecta) | CRITICAL | checkout | `resolutions` con `cross-spawn` `^7.1.0` en `src/checkout/package.json`; el `yarn.lock` queda en 7.1.2 | Corregido |

## Topic de alertas sin cifrado (PR #53, 02/12/2026)

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 02/12/2026 | Trivy config | AWS-0095: topic de SNS `tero-alertas` sin cifrado (`infra/shared/main.tf`) | HIGH | Infraestructura | Con la clave administrada `aws/sns`, CloudWatch no puede publicar en el topic; una clave propia de KMS no se justifica para avisos que solo traen el nombre y el estado de una alarma, sin datos de Tero. Excepción con `#trivy:ignore:AWS-0095` | Aceptado |
| 02/12/2026 | SonarCloud | `terraform:S6327`: el mismo topic sin cifrado (línea 57) | Baja | Infraestructura | Misma justificación que AWS-0095. Aceptado en SonarCloud con comentario | Aceptado |

## Lambda alert-notifier (PR #55, 03/12/2026)

| Fecha | Herramienta | Hallazgo (CVE o regla) | Severidad | Servicio | Acción | Estado |
| --- | --- | --- | --- | --- | --- | --- |
| 03/12/2026 | SonarCloud | Path traversal por argumento de línea de comandos en `src/alert-notifier/probar.py` | Alta | alert-notifier | El script abría cualquier archivo que se le pasara. Ahora solo acepta los `.json` de `eventos/` y abre el de esa lista, no la ruta recibida (commit 5e09733) | Corregido |
| 03/12/2026 | Trivy config | AWS-0095: topic de SNS `tero-notificaciones` sin cifrado (`infra/shared/notifier.tf`) | HIGH | Infraestructura | Misma justificación que `tero-alertas`: los avisos no traen datos de Tero y una clave propia de KMS no se justifica en el lab. Excepción con `#trivy:ignore:AWS-0095` | Aceptado |
| 03/12/2026 | SonarCloud | `terraform:S6327`: el mismo topic sin cifrado (línea 51) | Baja | Infraestructura | Misma justificación que AWS-0095. Aceptado en SonarCloud con comentario | Aceptado |
