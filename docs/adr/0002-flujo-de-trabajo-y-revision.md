# ADR-0002: GitHub Flow con revisión obligatoria desde una segunda cuenta

Fecha: 19/11/2026 · Estado: Aceptada

## Contexto

La letra pide Pull Requests revisados y una rama principal protegida. El trabajo es individual, así que no hay otra persona del equipo que pueda revisar. El docente autorizó por mail (18/11) aprobar los PRs desde una cuenta secundaria.

## Decisión

- GitHub Flow: `main` siempre desplegable; cada cambio entra desde una rama corta (`feature/`, `fix/`, `docs/`) por un Pull Request.
- Cada PR lo aprueba la cuenta revisora (`lyacusa999`). La protección de `main` exige 1 aprobación, descarta las aprobaciones si entran commits nuevos, exige los 12 jobs del CI en verde y la rama al día, y no tiene excepción para administradores.
- Merge con merge commit y borrado de la rama.

## Alternativas consideradas

- **Formar grupo:** no correspondía; el obligatorio se hizo en forma individual.
- **Mergear sin revisión:** no cumple con la letra y deja sin control lo que llega a `main`.

## Consecuencias

- Ningún cambio llega a `main` sin pasar por el CI y por una revisión, ni siquiera desde la cuenta administradora.
- La revisión queda registrada en cada PR (comentarios, respuestas y aprobación); los PRs están listados en `docs/evidencia/prs.md`.
- El diagrama de la estrategia de ramas está en `docs/diagramas/ramas.md`.
