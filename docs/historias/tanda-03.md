# Tanda 03 · El ciclo completo: desplegar, verificar, romper, recuperar y mostrar

**Estado:** cerrada (2026-12-22), por el camino corto. Avance: [PROGRESO.md](PROGRESO.md).

**Objetivo de la tanda:** al cerrarla, el GameDay se repite con un comando y deja sus series, y la ficha del portafolio usa esos datos.

Orden: KC-13a ([tanda 02](tanda-02.md)) → KC-16 → KC-18. Lo demás está en "Mejoras futuras" y nada de este camino depende de ello.

---

## KC-16 · GameDay reproducible, con sus series

**Como** visitante, **quiero** ver qué le pasó al sistema cuando se rompió, **para** creer en los SLOs.

**Criterios de aceptación**
- [x] Un comando por escenario (BD, réplica, saturación): estado estable → hipótesis → inyección → mitigación → veredicto.
- [x] Exporta a JSON las series de Prometheus (tráfico, 5xx, p95, réplicas arriba, burn rate, alertas) alineadas con los eventos.
- [x] Reporta tiempo de detección y de recuperación por escenario.
- [x] Los registros de noviembre se conservan como históricos. Traen los eventos, no las métricas: la gráfica de la ficha sale de una
      corrida nueva.

### R10 · Los tres escenarios

Registrada el 2026-12-22, **antes** de la primera corrida. **Una corrida por escenario**: muestra qué pasó esa vez, no un tiempo garantizado.

**Entorno.** Copia aislada de `platform/` (`keycloak-verify-prod-*`), con su propio Prometheus en `127.0.0.1:19090`: los mismos intervalos y las mismas
reglas de alerta, sin Alertmanager. Carga: k6 nominal (5 peticiones/s) y un login por segundo que hace de usuario.
**Límite conocido:** ese Prometheus tiene minutos de historia, no 30 días. Las ventanas de 1 h y 6 h del burn rate reaccionan antes que en un
despliegue con historia.

| | BD caída (`database`) | Réplica caída (`replica`) | Saturación (`saturation`) |
|---|---|---|---|
| **Estado estable** | 180 s sin alertas ni logins fallidos; si no, INCONCLUSO | Igual | Igual |
| **Falla** | Se detiene PostgreSQL, 300 s | `docker kill` de la réplica 2, 180 s | Réplicas a 0,15 CPU y k6 sube a 60 peticiones/s, 360 s |
| **Mitigación** | Se inicia PostgreSQL | Se inicia la réplica | Se quita la carga extra y vuelven a 2 CPU |
| **Hipótesis** | Los logins fallan. `PostgreSQLCaido` en menos de 2 min y luego `KeycloakDisponibilidadBurnRateAlto` | Ningún login falla. `KeycloakReplicaCaida` en menos de 2 min | Suben el p95 y los errores. Se dispara `KeycloakLatenciaBurnRateAlto` o `BalanceadorBurnRateAlto` |
| **Recuperado** | 10 logins seguidos con 200 en ≤ 250 ms | Las dos réplicas UP en HAProxy | Igual que la BD |

- **Detección:** de la falla a la primera alerta esperada en estado *firing*. **Recuperación:** de la mitigación al primer momento recuperado.
- **PASS:** al menos una alerta esperada se dispara durante la falla y el sistema se recupera en los 240 s de observación. En `replica`, además, 0
  logins fallidos. La duración de la falla es fija: si una alerta no alcanza a dispararse, se dice.
- Antes de inyectar se comprueba que el objetivo empieza por `keycloak-verify-`. Carga ajena: las mismas reglas de R9.

**Cierre (2026-12-22):** tres PASS, una corrida cada uno. Detección y recuperación: BD 92 s y 7 s; réplica 94 s y 7 s; saturación 190 s y 2 s.
Resumen y límites en `evidence/gameday/README.md`.

**Depende de:** KC-13a.

---

## KC-18 · Métricas y ficha del portafolio

**Como** visitante, **quiero** una ficha con datos reales, **para** entender el proyecto sin abrir el repo.

**Criterios de aceptación**
- [x] `metrics.extra.json`: casos y veredictos por nivel, defectos abiertos, políticas, alertas, detección y recuperación.
- [x] `graph` con los contenedores y conexiones, **generado desde el plan de Terraform**, no a mano.
- [x] Datos de la **onda con *kill* y *recover*** desde KC-16, en inglés, con fecha y condiciones.
- [x] Las seis secciones de la ficha: *The hard decision* propuesta, liveness frente a readiness en el balanceador.
- [x] La ficha dice que el origen fue en equipo y cuál fue el rol de Juan, sin nombres, y las cifras históricas de las actuales.

**Cierre (2026-12-22):** la ficha es `docs/portfolio/keycloak.md`; las series, `evidence/gameday/*.json`. `just regression` escribe `metrics.extra.json`:
el grafo sale del plan de `prod`, y los casos, veredictos y defectos se leen de `README.md`, que es donde se publican.

**Depende de:** KC-16.

---

## Mejoras futuras

Sin orden ni fecha. KC-15 y KC-17 usarían el ambiente efímero de KC-14.

### KC-11 · Lo que quedó abierto

- [ ] `D4-H3` es de seguridad: Juan decide cómo sigue. Es la última casilla de KC-11 ([tanda 02](tanda-02.md)).

### KC-16 · Hallazgo sin investigar

- [ ] Con la BD caída, 16 logins recibieron 400 en vez de 5xx, y el SLI de disponibilidad no los cuenta. Falta la causa.

### KC-13 · El resto

- [ ] **Fuerza bruta:** la protección queda activa en los realms que crea la plataforma, con su costo escrito (el dueño puede quedar
      fuera 61 s).
- [ ] **Un solo SLO:** la plataforma mide 95 % ≤ 250 ms y 99.5 % sin 5xx en el servidor; D4, p95 < 250 ms y errores < 0.1 % en el
      cliente. Un documento define ambos y cuándo se usa cada uno.
- [ ] **Ventanas del burn rate lento:** con degradación constante la ventana 1x se dispara siempre que la 3x, así que romper solo el
      umbral 3x no se nota en las pruebas (KC-06). Agregar un perfil que cambie en el tiempo para cubrir cada ventana por separado.

### KC-14 · Despliegue efímero en el CI

**Como** revisor, **quiero** que el PR levante la plataforma real y la pruebe, **para** no aprobar solo un plan.

**Criterios de aceptación**
- [ ] Un job aparte aplica Terraform (`dev`) en el Docker del runner, corre el *smoke* de sistema por el balanceador y destruye todo,
      falle o no. Se mide si cabe en el runner y se fija un tiempo máximo.
- [ ] Usa la imagen construida en el mismo run, por digest.
- [ ] `terraform plan` sin cambios después de aplicar.
- [ ] Secretos aleatorios por run y enmascarados. Logs y capturas como artefacto si falla.

### KC-15 · Compuerta canary con un token real

**Como** operador, **quiero** probar la primera réplica nueva antes de seguir, **para** que un despliegue "healthy" que no emite tokens
no llegue a las dos. Es la acción 2 del pre-mortem, aún pendiente.

**Criterios de aceptación**
- [ ] `deploy.ps1` pide un token a la réplica nueva y valida firma, *issuer* y expiración antes de devolverla al balanceador.
- [ ] Si falla, restaura la imagen anterior en esa réplica y termina con error.
- [ ] Prueba con dos imágenes o configuraciones defectuosas: `/token` con 500 e *issuer* incorrecto con 200. En ambas, 0 logins
      fallidos para el usuario.

### KC-17 · Restauración ensayada

**Como** operador, **quiero** restaurar la base desde un respaldo en un ambiente limpio, **para** que RPO y RTO sean medidos.

**Criterios de aceptación**
- [ ] `just restore-drill` respalda, borra el volumen de `dev`, restaura y corre el *smoke* de sistema.
- [ ] Compara conteos de realms, usuarios, clientes y organizaciones antes y después.
- [ ] Mide el tiempo contra RTO ≤ 60 min y deja escrito que RPO ≤ 6 h exige un respaldo programado.
- [ ] Solo acepta `dev`; con `prod` se niega.
