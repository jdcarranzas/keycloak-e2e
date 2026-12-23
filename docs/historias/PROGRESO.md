# Progreso · KC-13a → KC-16 → KC-18

Se actualiza al cerrar cada paso, para poder retomar. Última actualización: 2026-12-22.

**Etapa actual:** 3 · KC-18, rama `kc-18-portfolio`: escrito; falta fusionar su PR.
**Siguiente paso:** ninguno. Lo que sigue lo decide Juan (abajo).

## Hecho

- **Etapa 0.** PR #14 (KC-12) fusionado, CI de `main` en verde. Tandas 02 y 03 ajustadas al camino corto.
- La imagen publicada se descarga sin credenciales, así que QS-4 se puede medir.
- **Etapa 1.** PR #15 fusionado, CI de `main` en verde. QS-4 da 0 logins fallidos antes y después; KC9-H1
  corregido; HAProxy sigue con *liveness* (ADR-0004); QS-5 y el atributo de 256 medidos; regresión en verde. Evidencia: `verification/quality/evidence/KC-13a-despliegue.md`.
- **Etapa 2.** PR #16. Tres escenarios con un comando cada uno, aislados y con Prometheus propio. Tres PASS. Evidencia: `evidence/gameday/`.
- **Etapa 3.** `metrics.extra.json` con grafo desde el plan, y ficha en inglés en `docs/portfolio/keycloak.md`.

## Dudas para el final

- Los nombres de las seis secciones de la ficha: solo estaba acordado *The hard decision*. Los otros cinco son propuesta.
- El atributo de 256 (500 en 26.8.4, 400 en `d22c7c58`) quedó anotado en la fila D2-H1. Falta que Juan diga si lo acepta como diferencia de versión.
- Al arrancar una réplica fuera de un despliegue hubo un 503 con *liveness*. ADR-0004 lo anota como costo.
- El arreglo de KC9-H1 llega a `keycloak-prod` con el próximo despliegue, que hace Juan.
- Con la BD caída, 16 logins recibieron 400 en vez de 5xx, y el SLI no los cuenta. Causa sin investigar.
- La tanda 02, `DESPLIEGUE.md`, `OPERACION.md` y RB-01 todavía dicen que el paquete de GHCR es privado. Corregirlos no está en el alcance.
