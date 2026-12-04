# ADR-0003: Imágenes de contenedor mínimas, en dos etapas y sin root

Fecha: 19/11/2026 · Estado: Aceptada (actualizada el 22/11/2026)

## Contexto

Los Dockerfiles originales usaban una sola etapa, imágenes completas y el usuario root. Las imágenes se escanean con Trivy en cada PR y el pipeline bloquea las vulnerabilidades CRITICAL y HIGH (ADR-0004), así que cada paquete que sobra en la imagen es un posible hallazgo.

## Decisión

- **Dos etapas (multi-stage) en los 6 servicios:** la etapa de build tiene compiladores y dependencias de desarrollo; la imagen final lleva solo lo necesario para ejecutar.
- **Go (catalog, orders):** `distroless/static` con usuario `nonroot`. El binario es estático y no necesita nada más.
- **Node (ui, admin, checkout):** `node:22-alpine` con el usuario `node` que ya trae la imagen oficial. En la imagen final se quitan npm, npx, yarn y corepack.
- **Python (carts):** `python:3.12-alpine` con usuario 10001. El 19/11 se había elegido `python:3.12-slim`; el 22/11 se cambió a Alpine porque Trivy encontró 13 CVE en paquetes de Debian, casi todos sin parche. Se verificó que todas las dependencias tienen paquetes binarios para Alpine y que el flujo completo pasa con Newman.

## Alternativas consideradas

- **Una sola etapa:** la imagen final cargaría compiladores y dependencias de desarrollo.
- **Go en Alpine o en la imagen `golang` completa:** más paquetes, más superficie de ataque, sin ninguna ventaja para un binario estático.
- **Node completa o distroless de Node:** la completa es mucho más grande; distroless no deja una shell para diagnosticar.
- **Python completa o slim:** la completa es mucho más grande; slim traía CVE de Debian sin parche que habría que justificar uno por uno.
- **Dejar npm y yarn en las imágenes de Node:** la app no los usa para ejecutar y traían dependencias con CVE.

## Consecuencias

- Imágenes chicas, sin root y con muy pocos paquetes: el escaneo de Trivy pasa sin excepciones.
- En catalog y orders no se puede entrar al contenedor a diagnosticar (no hay shell); en las imágenes de Node no se puede instalar nada dentro del contenedor.
