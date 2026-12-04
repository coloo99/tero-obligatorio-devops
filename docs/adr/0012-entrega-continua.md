# ADR-0012: Entrega continua con aprobaciones y un único camino de despliegue

Fecha: 29/11/2026 · Estado: Aceptada

## Contexto

El CD tiene que llevar cada cambio de `main` a Dev solo, y a Test y Prod con control humano. Quien mergea no debería poder aprobar su propio pase a producción. El rollback tiene que ser confiable aunque se use pocas veces, y ninguna imagen debería publicarse sin pasar los mismos controles que el PR.

## Decisión

- **Environments `test` y `prod`** con aprobación obligatoria de la cuenta revisora (Required reviewers), Prevent self-review, sin bypass de administradores y solo desde ramas protegidas.
- **Un único despliegue** (`desplegar.yml` + `scripts/cd/desplegar.sh`) que usan el CD y el rollback (`rollback.yml`, manual con ambiente y tag).
- **El CD llama al CI** (`workflow_call`) antes de publicar, y el CI ya no corre solo en el push a `main`.
- **Grupo de concurrencia `cd`** compartido por el CD y el rollback, sin cancelar la corrida en curso.

## Alternativas consideradas

- **Desplegar a Test y Prod sin aprobación, o con la aprobación del mismo usuario que mergea:** no hay control independiente.
- **Un rollback con pasos propios:** sería un camino que solo se prueba cuando hay un problema.
- **Confiar en el CI del PR, o correr los dos workflows en paralelo:** el commit que queda en `main` (después del merge) no se vuelve a controlar, o se controla dos veces.

## Consecuencias

- Solo llega a Test y Prod lo que está en `main` y aprobó otra cuenta. Ni el administrador del repo puede saltear la aprobación.
- El rollback hace exactamente lo mismo que un despliegue, con un tag anterior. Probado el 30/11: de 1c907f2 a 491d557 en Dev en 3 min 47 s.
- Mientras una corrida espera la aprobación de Test, el rollback queda en espera: primero hay que rechazar ese pase (runbook `rollback.md`).
