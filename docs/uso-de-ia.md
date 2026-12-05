# Uso de inteligencia artificial

## Herramienta

**Claude** (Anthropic), usado como asistente durante todo el proyecto: en el chat, con acceso a la carpeta del repo en mi PC. No se usó ninguna otra herramienta de IA. Cada sesión quedó registrada en la columna "Uso de IA" de la [bitácora](bitacora.md).

## En qué se usó y qué hice yo

| Fase | Uso de IA | Qué hice yo |
| --- | --- | --- |
| 0 · Preparación | Análisis de la letra y del código de Tero; armado del plan de trabajo organizándolo por fases | Instalé las herramientas, copié Tero sin el historial y sin credenciales, creé el repo y el tablero, y consulté al docente cómo hacer la revisión de PRs siendo uno solo |
| 1 · Contenedores | Borradores de los Dockerfiles | Los probé con `docker compose` y una compra completa, regeneré los lockfiles, medí las imágenes antes y después, y revisé el PR #43 |
| 2 · Integración continua | Armado del workflow de CI y lectura de los logs de las corridas | Configuré SonarCloud, los secrets y la protección de `main`; corregí las vulnerabilidades hasta dejar el CI en verde y probé que Gitleaks frena un secreto falso |
| 3 · Terraform | Borrador del Terraform y explicación de cada módulo | Creé el bucket del estado, revisé cada `plan` antes de aplicarlo, verifiqué la RDS privada y el estado sin contraseñas, y encontré y borré un EKS olvidado que consumía saldo |
| 4 · Entrega continua | Borradores de los workflows de CD y rollback, y de los runbooks | Configuré los Environments con aprobación, probé el gate con un test roto (PR #50), el rollback (3 min 47 s) y la rotación de la credencial del admin |
| 5 · Observabilidad | Código de los logs en JSON y del módulo de observabilidad | Generé tráfico, disparé la alarma de 5xx a propósito y la diagnostiqué con el dashboard y los logs |
| 6 · Lambda | Código de la Lambda y su Terraform | La probé en local y en AWS, forcé una alarma real y resolví el quality gate del PR #55 |
| 7 · Documentación | Borradores de la documentación a partir de la bitácora y las decisiones | Revisé y corregí cada documento, completé los datos que faltaban y decidí qué se corrige ahora y qué en la Fase 8 |
| 8 · Ensayo y entrega | Comandos para corregir los issues de bash; lectura del README contra lo que pasó en el ensayo y redacción de los arreglos; generación de la documentación final en PDF y Word | Comprobé que los scripts corren con bash antes del merge, probé la carga de credenciales desde la rama, aprobé los pases a Test y Prod, seguí el README desde cero en un clon nuevo (local con Newman y Dev con `desplegar.sh`) marcando dónde me trababa, y revisé el diff de los arreglos antes del PR #59 |
| Todas | Guía paso a paso, consultas puntuales y diagnóstico de errores a partir de los logs | Ejecuté cada paso, revisé cada salida y cada PR, y anoté decisiones, problemas y saldo en la bitácora |

## Cómo se verificó

Nada de lo que propuso la IA entró al repo sin pasar por los mismos controles que cualquier cambio:

- **El pipeline:** todo el código pasó por los 12 checks del CI (Gitleaks, Semgrep, Trivy en dependencias, imágenes e IaC, SonarCloud y Newman) en un Pull Request.
- **La revisión:** cada PR lo revisó y aprobó la cuenta revisora, con comentarios respondidos cuando hizo falta (`docs/evidencia/prs.md`).
- **La ejecución real:** los Dockerfiles se construyeron y se probaron con `docker compose` y Newman; el Terraform se validó con `terraform validate`, se revisó cada `plan` antes del `apply` y se comprobó en la consola y por CLI; el CD, el rollback, la rotación de credenciales, las alarmas y la Lambda se probaron de punta a punta en AWS, con capturas en `docs/evidencia/`.
- **Los documentos:** se contrastaron con el código y con lo que pasó (fechas, tiempos y resultados de la bitácora).

## Errores de la IA que se detectaron

La IA se equivocó varias veces; se detectó al ejecutar o al revisar, y se corrigió:

- **Escribió que el HTTPS terminaba en el balanceador público,** cuando el Learner Lab no permite dominio ni certificado. Se corrigió en el informe de calidad y en el banco de preguntas (24/11).
- **Comandos del plan que no funcionaban:** `gh pr close` sin número, y `terraform init -backend=false` para validar sin AWS cuando ya había un backend configurado. Se probaron, fallaron y se corrigieron en el plan.
- **Dio por vigentes las credenciales de AWS en GitHub** cuando solo se habían renovado las de la PC. El CD falló con `ExpiredToken` y se agregó al plan recargarlas antes de cada merge.
- **Un README incompleto y un plan con nombres inconsistentes:** el README que se redactó en la Fase 7 no decía cómo generar `ADMIN_JWT_SECRET` ni de dónde sale el tag para desplegar a mano, dejaba `docker compose up` ocupando la terminal y ponía la operación diaria después del despliegue; el plan copiaba al zip un PDF con otro nombre. Se detectó en el ensayo desde cero y revisando el plan (5/12) y se corrigió en el PR #59.
- **Omisiones del plan:** el job `iac` no figuraba en ningún paso de la Fase 3, faltaban descripciones en 27 variables de Terraform y un comentario de `rds.force_ssl` no coincidía con el código. Se detectaron en las revisiones.

## Riesgos considerados

- **Respuestas incorrectas ("alucinaciones"):** se trataron como un riesgo real; por eso nada se aceptó sin ejecutarlo o contrastarlo con el código y la documentación oficial. La sección anterior lista los errores que aparecieron.
- **Privacidad y secretos:** no se compartieron contraseñas ni claves con la herramienta. Las credenciales del admin se generan con `openssl rand` en la terminal y van directo a Secrets Manager; la falla de catalog con la contraseña de RDS se diagnosticó sin mostrar la contraseña.
- **Autoría y comprensión:** cada archivo generado se revisó antes del commit y se explica en los ADRs, los runbooks y el banco de preguntas de la defensa. Lo que no se entendía se preguntó hasta poder explicarlo con palabras propias.

## Conclusión

La IA aceleró sobre todo la escritura de código repetitivo (Dockerfiles, YAML, Terraform), la lectura de logs largos y la redacción de la documentación. Las decisiones de diseño, la ejecución en AWS, la revisión de cada salida y la aprobación de cada cambio fueron mías. Lo que sostiene el trabajo no es que lo haya propuesto la IA, sino que pasó por el pipeline, por una revisión y por una prueba real.
