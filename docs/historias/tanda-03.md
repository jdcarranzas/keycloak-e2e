# Tanda 03 · El ciclo completo: desplegar, verificar, romper, recuperar y mostrar

**Estado:** en curso (2026-12-22), por el camino corto. Avance: [PROGRESO.md](PROGRESO.md).

**Objetivo de la tanda:** al cerrarla, el GameDay se repite con un comando y deja sus series, y la ficha del portafolio usa esos datos.

Orden: KC-13a ([tanda 02](tanda-02.md)) → KC-16 → KC-18. Lo demás está en "Mejoras futuras" y nada de este camino depende de ello.

---

## KC-16 · GameDay reproducible, con sus series

**Como** visitante, **quiero** ver qué le pasó al sistema cuando se rompió, **para** creer en los SLOs.

**Criterios de aceptación**
- [ ] Un comando por escenario (BD, réplica, saturación): estado estable → hipótesis → inyección → mitigación → veredicto.
- [ ] Exporta a JSON las series de Prometheus (tráfico, 5xx, p95, réplicas arriba, burn rate, alertas) alineadas con los eventos.
- [ ] Reporta tiempo de detección y de recuperación por escenario.
- [ ] Los registros de noviembre se conservan como históricos. Traen los eventos, no las métricas: la gráfica de la ficha sale de una
      corrida nueva.

**Depende de:** KC-13a.

---

## KC-18 · Métricas y ficha del portafolio

**Como** visitante, **quiero** una ficha con datos reales, **para** entender el proyecto sin abrir el repo.

**Criterios de aceptación**
- [ ] `metrics.extra.json`: casos y veredictos por nivel, defectos abiertos, políticas, alertas, detección y recuperación.
- [ ] `graph` con los contenedores y conexiones, **generado desde el plan de Terraform**, no a mano.
- [ ] Datos de la **onda con *kill* y *recover*** desde KC-16, en inglés, con fecha y condiciones.
- [ ] Las seis secciones de la ficha: *The hard decision* propuesta, liveness frente a readiness en el balanceador.
- [ ] La ficha dice que el origen fue en equipo y cuál fue el rol de Juan, sin nombres, y las cifras históricas de las actuales.

**Depende de:** KC-16.

---

## Mejoras futuras

Sin orden ni fecha. KC-15 y KC-17 usarían el ambiente efímero de KC-14.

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
