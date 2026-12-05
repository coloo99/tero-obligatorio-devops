# Informe de calidad

Análisis estático del código de Tero con SonarCloud (quality gate "Sonar way"). El análisis corre en el pipeline de CI en cada Pull Request y en cada push a `main`; el job falla si el quality gate no pasa.

## Resultados de SonarCloud

| Métrica | Inicial (21/11/2026) | Después del PR #46 (24/11/2026) | Final (main, 03/12/2026) |
| --- | --- | --- | --- |
| Quality gate (Sonar way) | No calculado (primer análisis) | Aprobado | Aprobado |
| Seguridad | 10 issues · nota C | 0 issues · nota A | 0 issues · nota A |
| Confiabilidad | 31 issues · nota C | 31 issues · nota C | 37 issues · nota C (6 nuevos, ver abajo) |
| Mantenibilidad (code smells) | 6 issues · nota A | 6 issues · nota A | 6 issues · nota A |
| Security Hotspots | 0 | 0 | 0 |
| Duplicación | 0,0 % | 0,0 % | 0,0 % |
| Cobertura | Sin datos (no hay tests unitarios) | Sin datos | Sin datos |
| Issues aceptados con justificación | — | 0 | 6 (Terraform, ver seguridad.md) |
| Riesgos de dependencias | 153 · nota D | No figura en el resumen | 5 · nota C (las dependencias vulnerables se controlan con Trivy, ver seguridad.md) |
| Líneas de código | 3,7 mil | 3,2 mil | 5,2 mil (con Terraform, workflows, scripts y la Lambda) |

Evidencia: final del 03/12 en `docs/evidencia/fase-7/02-sonar-final.png` (Overall Code) y `02b-sonar-confiabilidad.png` (issues de confiabilidad por fecha); inicial en `docs/evidencia/fase-2/03-sonar-inicial.png` y `04-sonar-inicial-detalle.png`; final en `10-sonar-final.png` (código nuevo) y `10b-sonar-final.png` (código total); corrección de seguridad en `docs/evidencia/fase-3/00-sonar-dockerfiles.png` y `00b` (antes, 10 abiertos) y `00c-sonar-despues.png` y `00d` (después, los 10 en estado Fixed).

Nota: la página Overview mostraba 41 issues (31 después del PR #46) y la suma de las tres categorías daba 47, porque un mismo issue puede afectar a más de una categoría (por ejemplo, seguridad y confiabilidad).

## Primer análisis desde el pipeline (PR #44, 22/11/2026)

Quality gate: **no aprobado**. Una condición falló: la nota de seguridad del código nuevo es C y el gate exige A. Sobre 169 líneas nuevas hubo 7 issues nuevos, 0 security hotspots, 0,0 % de duplicación y 7 riesgos de dependencias.

## Umbrales del quality gate

Se usa el quality gate "Sonar way" sobre el código nuevo: notas A en seguridad, confiabilidad y mantenibilidad, todos los security hotspots revisados y duplicación de 3 % o menos.

La cobertura no se evalúa porque Tero no tiene tests unitarios (`sonar.coverage.exclusions=**/*`). La calidad funcional se cubre con los tests de integración de Newman, que recorren el flujo de compra completo en cada corrida del pipeline.

## Hallazgos importantes

| Hallazgo | Servicio | Severidad | Acción |
| --- | --- | --- | --- |
| Descarga con curl que sigue redirecciones sin exigir HTTPS (`ci.yml`, instalación de Gitleaks) | Pipeline | Seguridad · media | Se fuerza HTTPS y TLS 1.2 (`--proto '=https' --tlsv1.2`) y que falle ante errores HTTP (`-f`) |
| `pip install semgrep` sin versión fija y permitiendo paquetes fuente con scripts de instalación (`ci.yml`) | Pipeline | Seguridad · media (2 issues) | Versión fija `semgrep==1.186.0` e instalación solo desde paquetes binarios (`--only-binary=:all:`) |
| `npx` instala paquetes en el momento y ejecuta sus scripts de instalación (`ci.yml`, tests de Newman) | Pipeline | Seguridad · media | Newman se instala en un paso aparte con versión fija `6.2.3` y `--ignore-scripts` |
| `npm ci` ejecuta los scripts de instalación de los paquetes (Dockerfiles de admin y ui) | admin, ui | Seguridad · media (2 issues) | `npm ci --ignore-scripts`; se verificó en `package-lock.json` que ningún paquete los necesita |
| pip puede compilar paquetes fuente (`setup.py`) y las dependencias no estaban fijadas con lock (Dockerfile de cart) | cart | Seguridad · media (2 issues) | `--only-binary=:all: --require-hashes`; `requirements.txt` pasa a ser un lock con las 23 dependencias, versión exacta y hash SHA-256, generado desde `requirements.in` |
| Express expone su versión en la cabecera `X-Powered-By` (`app.ts` de admin y ui) | admin, ui | Seguridad · baja (2 issues) | `app.disable('x-powered-by')` |
| URLs `http://` fijas como valor por defecto de los servicios internos (`ui/src/app.ts`) | ui | Seguridad · baja (4 issues) | Se quitan los valores por defecto: las URLs se leen solo de variables de entorno y, si falta una, el servicio no arranca. El tráfico es interno (red de Docker o VPC) y no sale a internet |

## Interpretación por fase

El quality gate aprobó en el PR #44 y en `main`: el código nuevo de la Fase 2 tiene 0 issues, 0,0 % de duplicación y nota A en seguridad. El gate de "Sonar way" evalúa solo el código nuevo, así que no se puede empeorar lo que ya existe.

Al cierre de la Fase 2, los números del código total no habían cambiado (10 issues de seguridad, 31 de confiabilidad y 6 de mantenibilidad): son problemas heredados del código original de Tero y de los Dockerfiles, que esa fase no tenía como objetivo. Las líneas bajaron de 3,7 mil a 3,2 mil porque dejaron de analizarse archivos de terceros.

Los 10 issues de seguridad se corrigieron en el PR #46 (24/11/2026): seis estaban en los Dockerfiles y en el `app.ts` de admin y ui, y cuatro eran URLs `http://` en ui. Seguridad pasó a 0 issues y nota A, y el total bajó de 41 a 31. Se corrigieron en código, sin marcarlos como aceptados en SonarCloud.

En el PR #48 (Fase 3, 28/11/2026) SonarCloud analizó por primera vez el Terraform de `infra/`. Ya no lo reporta como security hotspots sino como issues: marcó 4 de seguridad en `infra/envs/main.tf` (dos balanceadores sin access logs y dos listeners en HTTP), la nota de seguridad del código nuevo bajó a C y el quality gate falló. Los 4 son decisiones impuestas por el Learner Lab, así que se aceptaron en SonarCloud con su justificación (registrada en `seguridad.md`) y el gate pasó con 0 issues nuevos y 4 aceptados. A diferencia del PR #46, acá no se corrigieron en código: no hay forma de tener HTTPS sin dominio ni certificado, y los access logs quedan como mejora para una cuenta real.

En la Fase 5 (2/12/2026), al probar las alarmas, apareció un defecto de confiabilidad en checkout: confirmar un checkout que no existe (`POST /checkout/<id>/submit`) devuelve **500** en vez de **404**. El servicio detecta el caso (escribe "Checkout not found" en su log) pero tira una excepción genérica que Nest convierte en error interno. Para el usuario es un error del servidor y para el monitoreo cuenta como una falla real: 30 de estos pedidos dispararon la alarma de 5xx (ver `docs/runbooks/alarma-5xx.md`). Corrección propuesta: lanzar `NotFoundException` en ese caso. No se corrigió en esta fase porque se usó para probar la alarma; queda registrado como deuda.

## Estado final (05/12/2026)

El quality gate de `main` está aprobado. Seguridad y mantenibilidad tienen nota A, sin hotspots ni duplicación, sobre 5,2 mil líneas (casi el doble del inicio, por el Terraform, los workflows, los scripts y la Lambda). En los últimos 12 días entraron 2,9 mil líneas nuevas con 0,0 % de duplicación.

Confiabilidad pasó de 31 a 37 issues el 3/12 y volvió a 31 el 5/12. Los 31 son los heredados del código original (14 días de antigüedad, severidad media): casi todos de accesibilidad en los `index.html` de ui y admin (campos de formulario sin una etiqueta asociada), más `parseInt` en lugar de `Number.parseInt`, un contexto que no se reutiliza en `catalog/main.go` y una promesa sin `await` en `checkout/src/main.ts`.

Los 6 nuevos son del código propio de la Fase 4 y tienen severidad alta: la regla de bash que pide `[[ ]]` en lugar de `[ ]` en las condiciones, 5 veces en `scripts/cd/desplegar.sh` y 1 en `scripts/cargar-credenciales-github.sh`. El gate de `main` siguió aprobado, pero eran del proyecto y se corrigieron en el PR #58 (5/12): `[` por `[[` en las 6 líneas, después de comprobar que los dos scripts tienen `#!/usr/bin/env bash` y que el workflow los llama con `bash`. El merge disparó el CD y desplegó hasta Prod; el análisis de `main` sobre ese commit (`ded4072`) muestra 31 issues de confiabilidad (`docs/evidencia/fase-8/00-sonar-bash-corregido.png`).

Los 6 issues aceptados son los del Terraform (balanceadores sin access logs y en HTTP, y los dos topics de SNS sin cifrado), todos por límites del Learner Lab y justificados en `seguridad.md`.

## Recomendaciones

1. Corregir los 31 issues de confiabilidad heredados, empezando por la accesibilidad de los formularios, y el 500 de checkout.
2. Mantener el quality gate sobre código nuevo, para que la deuda no crezca.
3. Agregar tests unitarios para poder medir cobertura y sumarla al gate.
4. En una cuenta real, levantar las excepciones de infraestructura (HTTPS, access logs, cifrado de SNS) y revisar los 5 riesgos de dependencias que marca SonarCloud.
