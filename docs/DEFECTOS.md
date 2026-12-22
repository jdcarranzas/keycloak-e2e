# Defectos conocidos

Un FAIL conocido se registra aquí y queda como **fallo esperado estricto** en `verification/expected-failures.tsv`:
el comando de su suite exige que siga fallando. Si empieza a pasar, falla y se revisa este registro (no se borra en silencio).
El id lleva la entrega (`D2-H8`, `D3-H1`), porque las numeraciones de D2 y D3 se repiten.

| Id | Nivel | Caso | Qué falla | Evidencia | Estado |
|---|---|---|---|---|---|
| D2-H8 | Integración (D2, contrato K2, consumidor) | C-T | El cliente JS creado como en la Admin UI no tiene *timeout*: si Keycloak no responde, no reporta error en ≤ 10 s (K2-16). `C-T.fix` muestra la corrección propuesta (timeout 5000) y pasa. | `verification/integration/evidence/contratos-REQ-03.md` (K2-16, PC-6), `verification/integration/docs/guia-sustentacion.md` (H-8) | Abierto; fallo esperado en `just test` |
| D3-H1 | Sistema (D3, FR-06) | T24 | Un dominio exacto de 11 partes se acepta (201), aunque el límite documentado es 10. Sigue en 26.8.4. | `verification/system/evidence/implementacion-REQ-04-a-REQ-06.md` | Abierto; fallo esperado en `just verify-system` |
| D3-V1 | Sistema (D3, FR-03) | T10, T11 | Diferencia de versión, no regresión de la plataforma: 26.8.4 rechaza con 400 un alias con `*` o con `/` (`ReservedCharValidator`); `d22c7c58` los acepta (`OrganizationsValidation`). | `verification/system/evidence/KC-08-imagen-publicada.md` | Aceptado por el dueño del repo el 2026-12-22; fallo esperado en `just verify-system` hasta una versión que los acepte |
