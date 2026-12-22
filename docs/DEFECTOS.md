# Defectos conocidos

Un FAIL conocido se registra aquí y queda como **fallo esperado estricto** en `verification/expected-failures.tsv`:
`just test` exige que siga fallando. Si empieza a pasar, el comando falla y se revisa este registro (no se borra en silencio).

| Id | Nivel | Caso | Qué falla | Evidencia | Estado |
|---|---|---|---|---|---|
| H-8 | Integración (D2, contrato K2, consumidor) | C-T | El cliente JS creado como en la Admin UI no tiene *timeout*: si Keycloak no responde, no reporta error en ≤ 10 s (K2-16). `C-T.fix` muestra la corrección propuesta (timeout 5000) y pasa. | `verification/integration/evidence/contratos-REQ-03.md` (K2-16, PC-6), `verification/integration/docs/guia-sustentacion.md` (H-8) | Abierto; fallo esperado en `just test` |
