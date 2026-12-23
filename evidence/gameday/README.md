# GameDay reproducible (KC-16)

Fecha: 2026-12-22 (los JSON usan UTC: 2026-12-23). Keycloak 26.8.4, imagen publicada, en una copia aislada de `platform/`. Hipótesis, tiempos y
veredictos: [R10](../../docs/historias/tanda-03.md#r10--los-tres-escenarios), registrados antes de la primera corrida.

```bash
just gameday database      # o replica, o saturation; unos 13 min cada uno
```

**Una corrida por escenario.** Muestra qué pasó esa vez en esta máquina: no promete capacidad ni tiempos.

## Resultados

| Escenario | Detección | Recuperación | Para el usuario durante la falla | Veredicto |
|---|---|---|---|---|
| [BD caída](database.json), 300 s | **92 s**, `PostgreSQLCaido` | **7 s**: logins con 200 en ≤ 250 ms | 297 de 301 logins fallidos | PASS |
| [Réplica caída](replica.json), 180 s | **94 s**, `KeycloakReplicaCaida` | **7 s**: dos réplicas UP en HAProxy | 0 de 180 fallidos; 6 tardaron unos 3 s | PASS |
| [Saturación](saturation.json), 360 s | **190 s**, `BalanceadorBurnRateAlto` | **2 s**: logins con 200 en ≤ 250 ms | 341 de 361 fallidos | PASS |

**La saturación se provocó:** el script limitó cada réplica a 0,15 CPU (lo normal son 2) y subió la carga de 5 a 60 peticiones/s. No es la capacidad
normal de la plataforma.

Detección: de la falla a la primera alerta esperada en *firing*. Recuperación: de la mitigación al primer momento recuperado. PASS quiere decir que se
detectó y se recuperó, no que el usuario no lo notó.

## Alertas

- **Se dispararon todas las esperadas.** BD: `PostgreSQLCaido` (92 s) y `KeycloakDisponibilidadBurnRateAlto` (182 s). Réplica:
  `KeycloakReplicaCaida` (94 s). Saturación: `BalanceadorBurnRateAlto` (190 s) y `KeycloakLatenciaBurnRateAlto` (192 s).
- **Los tiempos del burn rate son optimistas.** Este Prometheus tenía minutos de historia, no 30 días: las ventanas de 1 h y 6 h suben mucho antes que
  en un despliegue con historia. `PostgreSQLCaido` y `KeycloakReplicaCaida` no dependen de eso.
- `KeycloakPresupuestoErrorAgotado` se disparó después de mitigar en BD y en saturación, por la misma falta de historia.
- **Las de burn rate seguían activas al terminar** los 240 s de observación. No se midió cuánto tardan en apagarse.

## Qué se aprendió

- **En saturación, el SLI de disponibilidad de Keycloak no vio nada:** su burn rate quedó en 0 mientras el balanceador entregaba cerca de 54 % de 5xx,
  que nunca llegaron a Keycloak. Lo detecta la alerta sobre HAProxy.
- **Con la BD caída, las dos réplicas siguieron UP** en el balanceador, como decidió el [ADR-0004](../../docs/adr/0004-liveness-en-el-balanceador.md).
- **Una réplica caída no falla logins, pero demora algunos:** los de los primeros 6 s esperaron unos 3 s, lo que dura `timeout connect`, antes de
  pasar a la otra réplica.
- **Con la BD caída, 16 logins recibieron 400 y no 5xx**, entre los segundos 80 y 95. El SLI solo cuenta 5xx, así que no los ve. No se investigó la causa.

## Límites

- Prometheus propio con los intervalos y las reglas de la plataforma, sin Alertmanager: se mide la alerta, no el aviso a una persona.
- La mitigación la hace el script a una hora fija. No hay tiempo de diagnóstico humano.
- Los registros de noviembre (`platform/gameday/registro-*.log`) son del GameDay del curso y se conservan como históricos.
