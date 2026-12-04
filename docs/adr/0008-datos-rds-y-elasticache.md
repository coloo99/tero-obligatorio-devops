# ADR-0008: PostgreSQL en RDS y Redis en ElastiCache

Fecha: 19/11/2026 · Estado: Aceptada (completada el 27/11/2026)

## Contexto

En local, Tero usa un contenedor de PostgreSQL con tres bases (`catalogdb`, `cartdb`, `orders`) que crea `init-db.sql`, y un contenedor de Redis para checkout. En AWS hacen falta servicios equivalentes que sobrevivan a los reinicios de las tareas y que el código actual pueda usar sin cambios grandes.

## Decisión

- **RDS PostgreSQL** (visto en T04) y **ElastiCache Redis,** los dos en subredes privadas.
- **Una tarea de ECS de un solo uso (`db-init`)** corre el mismo `init-db.sql` que se usa en local y crea `catalogdb`, `cartdb` y los permisos. `desplegar.sh` la ejecuta solo cuando la base es nueva.
- **`rds.force_ssl = 0`:** catalog y orders se conectan con `sslmode=disable` y admin sin SSL.
- **Arreglo en catalog (27/11):** la contraseña de la base se lee directo del entorno, porque la librería go-envconfig v0.1.1 expandía el `$` que tenía la contraseña generada por RDS.

## Alternativas consideradas

- **Redis como contenedor en ECS:** necesitaría descubrimiento de servicios, que no se vio en el curso, y se perdería en cada reinicio.
- **Crear las bases desde el código de cada servicio o a mano:** lo primero cambia el código; lo segundo no se puede repetir en cada ambiente nuevo.
- **Exigir SSL en la base:** implicaba cambiar el código de tres servicios.
- **Cambiar la contraseña de RDS por una sin `$` o actualizar go-envconfig:** RDS la genera al azar y la rota, así que el problema podía volver; actualizar la librería era un cambio más grande que las 4 líneas del arreglo.

## Consecuencias

- La base y Redis no dependen de las tareas; `db-init` deja su salida en CloudWatch (`/tero/<amb>/db-init`).
- El tráfico a la base va sin cifrar. No sale de la VPC y la base solo acepta conexiones desde el grupo de seguridad de las tareas; queda como mejora pasar a SSL cuando se actualice el código.
