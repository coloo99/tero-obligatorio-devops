# Estrategia de ramas

GitHub Flow: `main` siempre desplegable y protegida; todo cambio entra por una rama corta y un Pull Request revisado por otra cuenta, con los 12 checks del CI en verde. El merge es con merge commit, así cada fase queda visible en el historial.

| Prefijo | Para qué | Ejemplos |
| --- | --- | --- |
| `feature/` | Funcionalidad o infraestructura nueva | `feature/ci`, `feature/terraform`, `feature/cd`, `feature/notifier` |
| `fix/` | Corrección | `fix/calidad-dockerfiles` |
| `docs/` | Solo documentación y evidencia (no dispara el CD) | `docs/fase-4`, `docs/fase-6`, `docs/entrega` |
| `prueba/` | Demostraciones que no se mergean | `prueba/gate` (PR #50: test roto a propósito, merge bloqueado) |

```mermaid
gitGraph
    commit id: "Tero sin credenciales"
    branch feature/hardening-contenedores
    commit id: "Dockerfiles multi-stage"
    checkout main
    merge feature/hardening-contenedores id: "PR #43"
    branch feature/ci
    commit id: "CI con 6 controles"
    checkout main
    merge feature/ci id: "PR #44"
    branch fix/calidad-dockerfiles
    commit id: "Hallazgos de Sonar"
    checkout main
    merge fix/calidad-dockerfiles id: "PR #46"
    branch feature/terraform
    commit id: "Infra en Terraform"
    checkout main
    merge feature/terraform id: "PR #48"
    branch feature/cd
    commit id: "CD dev-test-prod"
    checkout main
    merge feature/cd id: "PR #49 (versión A)"
    branch prueba/gate
    commit id: "Test roto a propósito" type: REVERSE
    checkout main
    branch feature/cd-rollback
    commit id: "Rollback"
    checkout main
    merge feature/cd-rollback id: "PR #51 (versión B)"
    branch docs/fase-4
    commit id: "Runbooks"
    checkout main
    merge docs/fase-4 id: "PR #52"
    branch feature/observabilidad
    commit id: "Logs, dashboard, alarmas"
    checkout main
    merge feature/observabilidad id: "PR #53"
    branch docs/fase-5
    commit id: "Evidencia fase 5"
    checkout main
    merge docs/fase-5 id: "PR #54"
    branch feature/notifier
    commit id: "Lambda"
    checkout main
    merge feature/notifier id: "PR #55"
    branch docs/fase-6
    commit id: "Evidencia fase 6"
    checkout main
    merge docs/fase-6 id: "PR #56"
```

El historial real completo está en [docs/evidencia/fase-7/git-graph.txt](../evidencia/fase-7/git-graph.txt) (`git log --graph --oneline --all`).

## Reglas

1. Nadie hace push directo a `main`: la protección lo impide, también para administradores.
2. Una rama por tema, que se borra al mergear (`gh pr merge --merge --delete-branch`).
3. El PR describe qué cambia y cierra su tarjeta del tablero (`Closes #N`).
4. Si `main` avanzó, la rama se actualiza antes del merge (la protección lo exige).
5. Lo que llega a `main` con cambios de código se despliega a Dev solo; Test y Prod piden aprobación.
