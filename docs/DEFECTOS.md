# Defectos conocidos

Un FAIL conocido se registra aquí y queda como **fallo esperado estricto** en `verification/expected-failures.tsv`:
el comando de su suite exige que siga fallando. Si empieza a pasar, falla y se revisa este registro (no se borra en silencio).
El id lleva la entrega (`D2-H8`, `D3-H1`), porque las numeraciones de D2 y D3 se repiten.

| Id | Nivel | Caso | Qué falla | Evidencia | Estado |
|---|---|---|---|---|---|
| D2-H8 | Integración (D2, contrato K2, consumidor) | C-T | El cliente JS creado como en la Admin UI no tiene *timeout*: si Keycloak no responde, no reporta error en ≤ 10 s (K2-16). `C-T.fix` muestra la corrección propuesta (timeout 5000) y pasa. | `verification/integration/evidence/contratos-REQ-03.md` (K2-16, PC-6), `verification/integration/docs/guia-sustentacion.md` (H-8) | Abierto; fallo esperado en `just test` |
| D3-H1 | Sistema (D3, FR-06) | T24 | Un dominio exacto de 11 partes se acepta (201), aunque el límite documentado es 10. Sigue en 26.8.4. | `verification/system/evidence/implementacion-REQ-04-a-REQ-06.md` | Abierto; fallo esperado en `just verify-system` |
| D3-V1 | Sistema (D3, FR-03) | T10, T11 | Diferencia de versión, no regresión de la plataforma: 26.8.4 rechaza con 400 un alias con `*` o con `/` (`ReservedCharValidator`); `d22c7c58` los acepta (`OrganizationsValidation`). | `verification/system/evidence/KC-08-imagen-publicada.md` | Aceptado por el dueño del repo el 2026-12-22; fallo esperado en `just verify-system` hasta una versión que los acepte |
| D2-H1 | Integración (D2, S1, K1) | D4, D7, D8, D9 | Un texto más largo que la columna da 500 en vez de 400. Sigue en 26.8.4. | `verification/integration/evidence/s1-REQ-06.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H2 | Integración (D2, S1, K1) | D12 | Con 10 altas simultáneas del mismo nombre queda 1 fila, pero varias respuestas son 500 en vez de 409. Sigue en 26.8.4. | `verification/integration/evidence/s1-REQ-06.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H3 | Integración (D2, S1, K1) | D13 | Si la BD no responde, la petición sigue sin respuesta a los 35 s (se esperaba error en ≤ 30 s). Sigue en 26.8.4. | `verification/integration/evidence/s1-REQ-06.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H4, D2-H5 | Integración (D2, S3, K3 y K1) | M8 | Con una URL de 2048 caracteres el correo sale pero la invitación no se guarda (H4); la misma URL admite 2048 en una tabla y 255 en otra (H5). Sigue en 26.8.4. | `verification/integration/evidence/s3-REQ-07.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H6 | Integración (D2, S4, K4) | I3 | Un usuario de otro dominio no puede entrar por el IdP; la documentación dice que entra sin membresía. Sigue en 26.8.4. | `verification/integration/evidence/s4-REQ-08.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H7 | Integración (D2, S4, K4) | I7 | Un invitado de otro dominio también es rechazado; la documentación dice que la invitación prevalece. Sigue en 26.8.4. | `verification/integration/evidence/s4-REQ-08.md` | Abierto; fallo esperado en `just verify-integration` |
| D2-H9 | Integración (D2, flujos) | B1, B4 | Quien se registra por invitación queda `MANAGED`; según la documentación se esperaba `UNMANAGED`. Sigue en 26.8.4. | `verification/integration/evidence/flujos-REQ-10.md` | Abierto; fallo esperado en `just verify-integration` |
