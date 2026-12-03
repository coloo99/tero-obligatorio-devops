# ADR-0001: Repositorio público y nuevo, sin el historial original

Fecha: 18/11/2026 · Estado: Aceptada

## Contexto

Tero llegó con contraseñas escritas en el código y en `docker-compose.yml`, y con un historial de Git que las contiene. El proyecto necesita protección de ramas, aprobaciones en los Environments de GitHub y análisis de SonarCloud. En cuentas gratuitas de GitHub, la protección de ramas y las aprobaciones de Environments solo están disponibles en repositorios públicos, y SonarCloud es gratuito solo para repositorios públicos. Son las mismas herramientas que se usaron en los laboratorios del curso.

## Decisión

- El repositorio es público en GitHub.
- Se crea un repositorio nuevo, sin el historial original. Antes del primer commit se quitaron todas las credenciales del código; los valores pasan a `.env` (fuera del repo) en local y a Secrets Manager en AWS.

## Alternativas consideradas

- **Repositorio privado:** no permite protección de ramas ni aprobaciones de Environments en el plan gratuito, y SonarCloud sería pago.
- **Importar el código con su historial:** las contraseñas seguirían en los commits viejos aunque se borraran del código actual.

## Consecuencias

- Todo lo que entra al repo es visible para cualquiera: ningún secreto, mail ni dato de la cuenta de AWS puede quedar en archivos versionados. Gitleaks revisa el código y todo el historial en cada PR.
- Se pierde la historia de cambios del equipo original; el punto de partida queda documentado en `docs/evidencia/antes/`.
