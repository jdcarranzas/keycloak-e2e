# KC-13a · Despliegue sin cortes y política del balanceador

Fecha: 2026-12-22. Keycloak 26.8.4, imagen publicada con digest
`sha256:9d4749cd1b00fde63e25185e202f4706467d98884a0c6ee1d60414fad4206cd2`, en `platform/` aislado (`keycloak-verify-prod-*`). Hipótesis y
reglas: [R9](../../../docs/historias/tanda-02.md#r9--corrección-del-despliegue), registradas antes de medir.

**Las cifras comparan configuraciones en esta máquina (32 CPU, 43,6 GiB para Docker); no prometen capacidad.** Se midió de a un bloque a la
vez, con la carga revisada antes de cada uno. Las corridas completas no se versionan.

## QS-4: desplegar un cambio que reinicia las réplicas

Cambio: `keycloak_log_level` de INFO a WARN, con `deploy.ps1`. Un login cada 500 ms. Umbral: 0 fallidos en cada repetición, 1 comando, ≤ 5 min.

| Medición | Logins fallidos | Logins | Despliegue (s) | Veredicto |
|---|---|---|---|---|
| **Antes** del arreglo | 0 · 0 · 0 | 139 · 139 · 140 | 49,4 · 49,1 · 49,8 | PASS |
| **Después**, *liveness* | 0 · 0 · 0 | 135 · 140 · 138 | 47,4 · 49,6 · 49,0 | PASS |
| **Después**, *readiness* | 0 · 0 · 0 | 140 · 138 · 138 | 49,6 · 48,9 · 48,6 | PASS |

- **QS-4 ya pasaba.** La hipótesis era un FAIL y no se cumplió: el arreglo no mejora esta cifra. `deploy.ps1` saca la réplica con MAINT, espera 5 s y
  no la devuelve hasta que está sana.
- WARN quedó activo por su efecto: 0 registros INFO en las 18 réplicas nuevas, contra 39 o más en las viejas. La sesión abierta antes se renovó en las
  9 repeticiones.
- El cliente hace 2 logins por segundo: prueba continuidad, no capacidad. Un corte más corto que 500 ms puede no verse.
- El apagado gradual (`KC_SHUTDOWN_DELAY`) no se tocó: ninguna evidencia lo pidió.

## KC9-H1: el *health check* que aceptaba cualquier `"UP"`

Con la BD detenida, `/health/ready` responde 503 con estado general `DOWN`, y tres de sus cuatro chequeos dicen `UP`. En la misma réplica y en el
mismo momento, en las tres corridas de abajo: el chequeo viejo da la réplica **por sana** (exit 0) y el nuevo, que exige el código 200, **no** (exit 1).

## Las dos políticas

Un login, *discovery* y JWKS cada 500 ms. Una corrida por política.

| Prueba | *Liveness* | *Readiness* |
|---|---|---|
| **BD caída 60 s**: fallos hasta 60 s después de iniciarla | **123 de 723** | **487 de 732** |
| Login | 123 con 500 | 25 con 500 y 154 con 503 |
| *Discovery* y JWKS | 0 | 308 con 503 |
| **Réplica caída y arrancando**: fallos | **1 de 453**, un 503 | **0 de 462** |

- Con *readiness*, HAProxy se quedó sin réplicas unos 10 s después de detener la BD y contestó 503 a todo.
- El 503 de *liveness* llegó 0,3 s después de que la réplica volviera al balanceo: `/health/live` responde antes de que la réplica atienda.
- **Elegida: *liveness***, por la regla de R9 ([ADR-0004](../../../docs/adr/0004-liveness-en-el-balanceador.md)).
- **Una corrida se repitió.** La primera con *readiness* salió INCONCLUSO (343 fallos con la BD caída): un login enviado 79 ms antes de detener la BD
  se contó como fallo previo. Se dejó 1 s entre el cambio de fase y la falla, y se repitió solo esa. Las dos superan a *liveness*, pero difieren
  bastante: una corrida no da una cifra precisa.

## QS-5 en `platform/`

| Vía | Datos | Cambios en el *token* de `sq-login` | Veredicto |
|---|---|---|---|
| Guía (`portal-b2b`) | 3 de 3 | **2** | FAIL, como en compose (D4-H2) |
| *Mapper* propio (`facturacion`) | 3 de 3 | 0 | PASS |

## Atributo de 256 caracteres (QS-6)

El mismo caso, en el mismo compose y con datos nuevos; solo cambia la imagen.

| Imagen | Respuesta | Casos |
|---|---|---|
| `d22c7c58` (entrega) | 400, `Attribute value must not exceed 255 characters` | 4 de 4 |
| 26.8.4 | 500; en el log, `value too long for type character varying(255)` | 3 de 4 |

**Causa: la versión.** `d22c7c58` valida la longitud en `GroupAdapter.checkAttribute`; el código de 26.8.4 no tiene ese método. No se marca como
fallo esperado.

## Regresión

| Prueba | Resultado |
|---|---|
| `just verify-system` | 57 casos: 54 PASS y los mismos 3 fallos esperados |
| QS-1 (20 usuarios, una corrida) | p95 38,2 ms y 0 % de errores: PASS. En KC-12, 41,1 ms |

## Hipótesis de R9

| Hipótesis | Resultado |
|---|---|
| QS-4 antes: FAIL en al menos una repetición | **No se cumplió**: 0 · 0 · 0 |
| QS-4 después: 0 fallos en 3 de 3 con las dos políticas | Se cumplió, pero antes también |
| BD caída: menos fallos con *liveness* | Se cumplió |
| Réplica arrancando: 0 con *readiness*, alguno con *liveness* | Se cumplió |
| QS-5: guía FAIL y *mapper* propio PASS | Se cumplió |
| Atributo: 500 en 26.8.4 y 400 en `d22c7c58` | Se cumplió |
