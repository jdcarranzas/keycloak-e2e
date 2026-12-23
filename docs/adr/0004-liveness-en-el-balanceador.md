# 0004 · HAProxy revisa liveness; el contenedor y el despliegue, readiness

**Estado:** aceptada (2026-12-22), por la regla que Juan fijó antes de medir (R9). **Relacionado:** KC-13a.

## Contexto

HAProxy necesita saber si una réplica atiende. Keycloak ofrece dos respuestas: `/health/live` (el proceso está vivo) y `/health/ready`
(además, llega a la base de datos). La plataforma usaba *liveness*; la entrega 4, *readiness*. La base es **compartida**: si cae, con
*readiness* salen las dos réplicas a la vez.

Regla, en este orden: 0 logins fallidos al desplegar (QS-4); menos fallos con la BD caída; si empatan, *readiness*.

## Medición

Keycloak 26.8.4 en `platform/`, aislado, 2026-12-22. Detalle en
[KC-13a](../../verification/quality/evidence/KC-13a-despliegue.md). Las cifras comparan configuraciones en una máquina; no prometen capacidad.

| Prueba | *Liveness* | *Readiness* |
|---|---|---|
| QS-4, logins fallidos (3 repeticiones) | 0 · 0 · 0 | 0 · 0 · 0 |
| BD caída 60 s: peticiones fallidas (una corrida) | **123 de 723** | 487 de 732 |
| De ellas, *discovery* y JWKS | 0 | 308 |
| Réplica que se cae y arranca (una corrida) | 1 de 453 | 0 de 462 |

## Decisión

- **HAProxy revisa `/health/live`.** Empatan al desplegar y falla menos con la BD caída: ningún login funciona con ninguna de las dos, pero
  con *liveness* las aplicaciones siguen validando *tokens* con las llaves que Keycloak tiene en caché.
- **El *health check* del contenedor exige 200 en `/health/ready`** y `deploy.ps1` espera a que se cumpla. Al desplegar sí importa que la réplica
  llegue a la base antes de recibir tráfico, y ahí se trata de una réplica, no de las dos.
- **`init-state down`:** una réplica que vuelve no recibe peticiones antes de su primer chequeo.

La variable `lb_health_path` permite repetir la prueba con la otra política; su valor por defecto es `/health/live`.

## Lo que cuesta

- `/health/live` responde 200 un instante antes de que la réplica atienda: al arrancar una réplica fuera de un despliegue hubo **un** 503, 0,3 s
  después de volver al balanceo. En un despliegue no pasa, porque `deploy.ps1` espera antes a `/health/ready`.
- Con la BD caída, HAProxy ve las réplicas sanas. Avisan `PostgreSQLCaido` y el burn rate, no el balanceador.

## Alternativas

- **_Readiness_ en HAProxy:** 0 fallos al arrancar una réplica, a cambio de 503 a todo mientras la base no responde.
- **_Readiness_ con el último servidor siempre activo:** no se probó.
