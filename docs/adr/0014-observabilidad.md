# ADR-0014: Logs en JSON, tres alarmas y avisos por SNS

Fecha: 02/12/2026 · Estado: Aceptada

## Contexto

Cada framework escribía los logs en su propio formato, lo que impedía buscar en los 6 servicios a la vez. Hace falta saber cuándo la tienda falla o está lenta sin mirar el dashboard todo el tiempo, y que el aviso llegue aunque se destruya el ambiente cada día.

## Decisión

- **Logs en JSON con los mismos campos en los 6 servicios** (`time`, `level`, `service`, `msg`; los pedidos agregan `method`, `path`, `status` y `duration_ms`), escritos a la salida estándar. ECS los manda a CloudWatch Logs (`/tero/<amb>/<servicio>`). Una consulta guardada (`tero-<amb>/errores`) busca en todos.
- **El código de logs se copia en cada servicio** (`log.ts` en ui y admin, `logging.go` en catalog y orders) y esas copias no cuentan como duplicación en SonarCloud.
- **Un dashboard por ambiente y tres alarmas:** 5xx de la tienda (más de 10 en 5 minutos), latencia p95 (más de 1 s en 3 de 5 minutos) y CPU (más de 80 % durante 10 minutos, el máximo de los 6 servicios con metric math). Sin datos no se disparan. Cada una tiene su runbook.
- **Topic `tero-alertas` y suscripción por mail en `infra/shared`;** el mail se pasa con `-var`.
- **Topic sin cifrado:** excepción AWS-0095 de Trivy y `terraform:S6327` de SonarCloud, aceptadas.

## Alternativas consideradas

- **Dejar el formato de cada framework o agregar un agente que convierta los logs:** no se puede consultar todo junto, o se suma un componente.
- **Una biblioteca de logs compartida:** cada servicio se construye por separado; habría que publicar un paquete por lenguaje.
- **Alarmas por servicio o sobre los logs:** más alarmas para mantener; las tres elegidas cubren lo que ve el usuario (errores y lentitud) y la causa más común (falta de CPU).
- **Un topic por ambiente o el mail en el tfvars:** la suscripción habría que confirmarla cada día, y el mail quedaría en el repo, que es público.
- **Cifrar el topic con `aws/sns` o con una clave propia de KMS:** con `aws/sns` CloudWatch no puede publicar; una clave propia no se justifica para avisos sin datos de Tero.

## Consecuencias

- Un solo lugar para buscar errores de todos los servicios.
- Probado el 2/12 con la alarma de 5xx: aviso en 5 minutos, diagnóstico con el dashboard y la consulta, y aviso de vuelta a OK.
- El formato de logs se mantiene a mano en 4 archivos.
