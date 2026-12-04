# ADR-0011: Cada imagen se construye una vez y el mismo tag se promueve hasta Prod

Fecha: 24/11/2026 · Estado: Aceptada (completada el 29/11/2026)

## Contexto

Si cada ambiente construyera su propia imagen, lo que llega a Prod podría no ser exactamente lo que se probó en Dev y Test (otra versión de una dependencia, otra imagen base). También hace falta saber en todo momento qué versión corre en cada ambiente y poder volver a una anterior.

## Decisión

- **El tag de cada imagen es el SHA corto del commit.** El job `version` del CD lo calcula una sola vez y `/version` de la tienda lo muestra.
- **Cada imagen se construye una sola vez** (job `publicar`, después de pasar Trivy) y ese mismo tag se despliega en Dev, Test y Prod.
- **ECR con tags inmutables,** escaneo al subir y una política que guarda las últimas 20 imágenes por repositorio.

## Alternativas consideradas

- **Construir una imagen por ambiente:** lo que se prueba no es lo que se despliega.
- **`latest` o tags mutables:** no se sabe qué código corre ni se puede volver atrás con seguridad.
- **Un número de versión manual:** depende de que alguien se acuerde de cambiarlo.

## Consecuencias

- Lo que se probó en Dev y Test es exactamente lo que llega a Prod, y cada ambiente se rastrea hasta su commit.
- Nadie puede pisar una versión publicada. Si se relanza el pipeline, `publicar` ve que la imagen ya está y no la vuelve a construir.
- El rollback es desplegar un tag anterior que ya está en ECR (ADR-0012), mientras esté entre las últimas 20 imágenes.
- El escaneo de ECR suma un segundo control al Trivy del pipeline; sus resultados llegan a la Lambda de avisos (ADR-0015).
