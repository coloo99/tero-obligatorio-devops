# ADR-0005: Quality gate de SonarCloud sin cobertura

Fecha: 22/11/2026 · Estado: Aceptada

## Contexto

SonarCloud analiza el código en cada PR y su quality gate es uno de los checks requeridos (job `calidad`, con `sonar.qualitygate.wait=true`). El gate por defecto exige un porcentaje de cobertura de tests sobre el código nuevo, pero Tero no tiene tests unitarios.

## Decisión

- El gate no usa cobertura (`sonar.coverage.exclusions=**/*`). Se basa en seguridad, confiabilidad, mantenibilidad, security hotspots y duplicación.
- El comportamiento de la aplicación se prueba con los tests de integración de Newman (job `test`), que recorren el flujo completo de compra contra Tero levantado con `docker compose`.
- El código de logs que se copia a propósito en cada servicio (ADR-0014) se excluye del cálculo de duplicación.

## Alternativas consideradas

- **Exigir un porcentaje de cobertura:** fallaría siempre, porque no hay tests unitarios. Escribirlos para los 6 servicios en 4 lenguajes está fuera del alcance de la consultoría.

## Consecuencias

- El gate sigue frenando bugs, vulnerabilidades y código duplicado.
- La falta de tests unitarios queda como recomendación en `docs/informes/calidad.md`.
