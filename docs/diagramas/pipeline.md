# Pipeline de CI/CD

## CI: en cada Pull Request a `main` (`.github/workflows/ci.yml`)

Los 12 jobs son checks requeridos por la protección de `main`: si cualquiera falla, el PR no se puede mergear. Además el PR necesita la aprobación de otra cuenta.

```mermaid
flowchart LR
    pr([Pull Request a main]) --> secretos & sast & sca & iac & calidad & test & imagenes

    secretos["secretos<br/>Gitleaks: código e historial"]
    sast["sast<br/>Semgrep"]
    sca["sca<br/>Trivy fs: dependencias"]
    iac["iac<br/>Trivy config: Terraform"]
    calidad["calidad<br/>SonarCloud + quality gate"]
    test["test<br/>docker compose + Newman"]
    imagenes["imagenes ×6<br/>build + Trivy image<br/>CRITICAL/HIGH bloquea"]

    secretos & sast & sca & iac & calidad & test & imagenes --> gate{"12 checks en verde<br/>+ 1 aprobación"}
    gate -->|sí| merge([Merge a main])
    gate -->|no| bloqueado([Merge bloqueado])
```

## CD: en cada push a `main` que cambie código (`.github/workflows/cd.yml`)

La imagen se construye una sola vez, con el SHA corto del commit como tag, y ese mismo tag se promueve de ambiente en ambiente: lo que se probó es lo que llega a producción.

```mermaid
flowchart LR
    push([Push a main]) --> ci["ci<br/>los mismos 12 controles"]
    push --> version["version<br/>tag = SHA corto"]
    ci & version --> publicar["publicar ×6<br/>build + Trivy + push a ECR"]
    publicar --> dev["dev<br/>desplegar.sh"]
    dev --> aprob1{{"Aprobación<br/>environment test"}}
    aprob1 --> test["test<br/>desplegar.sh + Newman"]
    test --> aprob2{{"Aprobación<br/>environment prod"}}
    aprob2 --> prod["prod<br/>desplegar.sh"]
```

Cada despliegue corre `scripts/cd/desplegar.sh <ambiente> <tag>`:

```mermaid
flowchart LR
    a["1. El tag está<br/>en los 6 ECR"] --> b["2. terraform apply<br/>con ese tag"] --> c["3. db-init<br/>si la base es nueva"] --> d["4. Servicios estables<br/>con ese tag"] --> e["5. /health y /version"]
```

- **Aprobaciones:** los environments `test` y `prod` piden la aprobación de la cuenta revisora; quien lanzó la corrida no puede aprobarla y no hay excepción para administradores.
- **Una corrida a la vez:** el CD y el rollback comparten el grupo de concurrencia `cd`; una corrida nueva espera a que termine la anterior, nunca la corta a la mitad.
- **Fallas:** si ECS no logra levantar la versión nueva, el circuit breaker vuelve a la anterior y el paso 4 falla el despliegue.

## Rollback (`.github/workflows/rollback.yml`)

```mermaid
flowchart LR
    manual([Actions → Rollback<br/>ambiente + tag]) --> desplegar["desplegar.yml<br/>mismo despliegue que el CD"] --> listo(["Ambiente con el tag elegido<br/>(probado: 3 min 47 s)"])
```

No reconstruye nada: usa una imagen que ya está en ECR. Detalle en [docs/runbooks/rollback.md](../runbooks/rollback.md).
