# ADR-0004: El pipeline bloquea toda vulnerabilidad CRITICAL o HIGH

Fecha: 22/11/2026 · Estado: Aceptada

## Contexto

El punto 5.2 de la letra pide que el pipeline frene las vulnerabilidades graves. Hay que decidir qué pasa con las que no tienen parche, con qué herramientas se escanea cada cosa y cómo se protege el propio pipeline. En marzo de 2026 atacaron `aquasecurity/trivy-action` y reescribieron sus tags para que apuntaran a código que robaba credenciales (CVE-2026-33634).

## Decisión

- **Toda vulnerabilidad CRITICAL o HIGH bloquea el PR**, tenga parche o no. Una sin parche solo pasa si se justifica por escrito en `.trivyignore` (paquete, servicio, motivo y fecha de revisión) y se registra en `docs/informes/seguridad.md`.
- **Una sola herramienta para dependencias, imágenes e infraestructura:** Trivy en modo `fs` (dependencias), `image` (las 6 imágenes) y `config` (Terraform). Las excepciones de Terraform van junto al recurso con `#trivy:ignore:<regla>` y su justificación.
- **Las actions de terceros se fijan por SHA de commit**, no por tag.
- **Las dependencias se actualizan dentro de la versión mayor** cuando el parche ya está ahí (por ejemplo, checkout sigue en NestJS 11).

## Alternativas consideradas

- **Bloquear solo las que tienen parche (`ignore-unfixed`):** dejaría pasar vulnerabilidades graves sin que nadie las mire.
- **Checkov o tfsec para la infraestructura:** funcionan, pero suman otra herramienta; Trivy ya está en el pipeline y es la que se vio en el curso (T09).
- **Fijar las actions por tag (`@v5`):** un tag se puede reescribir; un SHA no.
- **Pasar a NestJS 12:** un cambio de versión mayor podía romper el código y no hacía falta para los parches.

## Consecuencias

- Ninguna vulnerabilidad grave llega a una imagen publicada sin una decisión escrita. Hasta ahora todas tuvieron arreglo (por ejemplo, `apk upgrade` en las imágenes de Node y `resolutions` de cross-spawn en checkout, PR #53); las únicas excepciones son de infraestructura y están justificadas en `seguridad.md`.
- Una vulnerabilidad publicada después de un merge puede frenar un PR que no tocó ese servicio: hay que corregirla en ese momento.
- Actualizar una action implica cambiar el SHA a mano.
