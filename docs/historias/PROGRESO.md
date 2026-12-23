# Progreso · KC-13a → KC-16 → KC-18

Última actualización: 2026-12-22.

**Estado:** cerrado. Las tres etapas están fusionadas y las tandas 02 y 03, cerradas. Lo aplazado está en "Mejoras futuras" de la
[tanda 03](tanda-03.md#mejoras-futuras).

## Hecho

- **Etapa 0.** PR #14 (KC-12) fusionado, CI de `main` en verde. Tandas 02 y 03 ajustadas al camino corto.
- La imagen publicada se descarga sin credenciales, así que QS-4 se puede medir.
- **Etapa 1.** PR #15 fusionado, CI de `main` en verde. QS-4 da 0 logins fallidos antes y después; KC9-H1
  corregido; HAProxy sigue con *liveness* (ADR-0004); QS-5 y el atributo de 256 medidos; regresión en verde. Evidencia: `verification/quality/evidence/KC-13a-despliegue.md`.
- **Etapa 2.** PR #16 fusionado, CI de `main` en verde. Tres escenarios con un comando cada uno, aislados y con Prometheus propio. Tres PASS. Evidencia: `evidence/gameday/`.
- **Etapa 3.** PR #17 fusionado, CI de `main` en verde. `metrics.extra.json` con grafo desde el plan, y ficha en inglés en `docs/portfolio/keycloak.md`.

## Dudas, resueltas o aplazadas

- **Atributo de 256** (500 en 26.8.4, 400 en `d22c7c58`): Juan lo aceptó como diferencia de versión. Anotado en D2-H1 de `docs/DEFECTOS.md`.
- **Un 503 al arrancar una réplica** fuera de un despliegue: es el costo de *liveness* que acepta el ADR-0004.
- **Logins con 400 con la BD caída:** aplazado a "Mejoras futuras".
- **Paquete de GHCR:** los documentos ya dicen que es público.
- **`keycloak-prod`:** el arreglo de KC9-H1 le llega con el próximo despliegue, que hace Juan.
