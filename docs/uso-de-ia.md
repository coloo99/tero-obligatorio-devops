# Uso de inteligencia artificial

## Herramienta

**Claude** (Anthropic), usado como asistente durante todo el proyecto: en el chat, con acceso a la carpeta del repo en mi PC. No se usó ninguna otra herramienta de IA. Cada sesión quedó registrada en la columna "Uso de IA" de la [bitácora](bitacora.md).

## En qué se usó

| Fase | Uso |
| --- | --- |
| 0 · Preparación | Análisis de la letra y del código de Tero; armado del plan de trabajo por fases; comparación del plan con el contenido del curso para usar las mismas herramientas (workspaces, ALB interno, Trivy para IaC); script de verificación de herramientas |
| 1 · Contenedores | Dockerfiles multi-stage por lenguaje; regeneración de los lockfiles; comparación del tamaño de las imágenes; redacción de las decisiones de imágenes base |
| 2 · Integración continua | Armado del workflow de CI y de los tests de Newman; lectura de los logs de cada corrida; actualización de dependencias y Dockerfiles para resolver los hallazgos de Trivy; redacción de `seguridad.md` |
| 3 · Terraform | Generación del Terraform (módulos `network`, `data` y `ecs-service`, `infra/shared` e `infra/envs`) y explicación módulo por módulo; correcciones pedidas por SonarCloud y Trivy; diagnóstico de la falla de catalog con la contraseña de RDS a partir de los logs y del código de go-envconfig |
| 4 · Entrega continua | Workflows de CD, despliegue y rollback; `desplegar.sh`; script de carga de credenciales; endpoint `/version`; configuración de los Environments por la API; diagnóstico del `ExpiredToken`; redacción de los runbooks de rollback y rotación |
| 5 · Observabilidad | Logs en JSON en los 6 servicios; módulo `observability` (dashboard, alarmas y consulta guardada); topic de alertas; runbooks de las tres alarmas |
| 6 · Lambda | Código de la Lambda, su prueba local y su Terraform; corrección del path traversal; diagnóstico del quality gate, del 429 de Trivy y del `ExpiredToken` |
| 7 · Documentación | Borradores del README, de los diagramas, de los ADRs, de los informes, de estas lecciones y de este documento, a partir de la bitácora, las decisiones y el código |
| Todas | Guía paso a paso, revisión de las salidas de los comandos y de las capturas, banco de preguntas para la defensa |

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
- **Omisiones del plan:** el job `iac` no figuraba en ningún paso de la Fase 3, faltaban descripciones en 27 variables de Terraform y un comentario de `rds.force_ssl` no coincidía con el código. Se detectaron en las revisiones.

## Riesgos considerados

- **Respuestas incorrectas ("alucinaciones"):** se trataron como un riesgo real; por eso nada se aceptó sin ejecutarlo o contrastarlo con el código y la documentación oficial. La sección anterior lista los errores que aparecieron.
- **Privacidad y secretos:** no se compartieron contraseñas ni claves con la herramienta. Las credenciales del admin se generan con `openssl rand` en la terminal y van directo a Secrets Manager; la falla de catalog con la contraseña de RDS se diagnosticó sin mostrar la contraseña.
- **Autoría y comprensión:** cada archivo generado se revisó antes del commit y se explica en los ADRs, los runbooks y el banco de preguntas de la defensa. Lo que no se entendía se preguntó hasta poder explicarlo con palabras propias.

## Conclusión

La IA aceleró sobre todo la escritura de código repetitivo (Dockerfiles, YAML, Terraform), la lectura de logs largos y la redacción de la documentación. Las decisiones de diseño, la ejecución en AWS, la revisión de cada salida y la aprobación de cada cambio fueron mías. Lo que sostiene el trabajo no es que lo haya propuesto la IA, sino que pasó por el pipeline, por una revisión y por una prueba real.
