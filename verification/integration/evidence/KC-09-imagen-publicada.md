# KC-09 · Suite de integración contra la imagen publicada

Medido el 2026-12-22 en Windows 11 con Docker Desktop (32 CPU). Imagen: la de `prod.tfvars`,
`ghcr.io/jdcarranzas/keycloak-e2e@sha256:9d4749cd1b00fde63e25185e202f4706467d98884a0c6ee1d60414fad4206cd2` (Keycloak 26.8.4).
Las dos columnas usan el mismo runner (`just verify-integration`) y las mismas pruebas: solo cambia la imagen. No hay columna de
`platform/`: D2 crea su propio entorno con Testcontainers, así que la topología no cambia.

| Suite (PASS / FAIL) | `d22c7c58` | 26.8.4 publicada | Duración |
|---|---|---|---|
| S1 · PostgreSQL | 10 / 6 | 10 / 6 | 163 s · 135 s |
| S3 · SMTP | 9 / 1 | 9 / 1 | 75 s · 65 s |
| S4 · IdP | 5 / 2 | 5 / 2 | 139 s · 125 s |
| S2 · contrato, proveedor | 16 / 0 | 15 / 1 | 71 s · 62 s |
| Flujos | 3 / 2 | 3 / 2 | 90 s · 81 s |
| **Total** | **43 / 11** | **42 / 12** | 600 s · 511 s |

Con la imagen publicada la suite termina en exit 0: los 12 FAIL son esperados. La columna `d22c7c58` es de la corrida anterior al
ajuste de M3, salvo S3, que se repitió con la prueba ajustada; 600 s es el total de aquella corrida.

Son 54 de los 71 veredictos de la entrega; los otros 17 son el lado consumidor de S2, que corre en `just test` (16 PASS y C-T,
`D2-H8`). Con `d22c7c58` se repite la entrega: 59 PASS y 12 FAIL en total. `Req00KeycloakImageTest` corre aparte y pasa en las dos.

## Qué cambió y por qué

- **A1 (versión, `D2-V1`).** Crear con el alias reservado `*` responde 400 en las dos, pero 26.8.4 devuelve `{"error": …}` y el contrato pide
  `{"errorMessage": …}`. Cambia el cuerpo del error, no el rechazo: no es una regresión. Es el mismo cambio de
  validación de `D3-V1` (KC-08). Juan lo aceptó como fallo esperado; el contrato no cambia.
- **M3 (la prueba, no el sistema; corregida).** El enlace de la invitación abre el registro en las dos. En 26.8.4 el botón es
  `<input value="Register">` y la prueba buscaba "Register" en el texto visible, que no incluye el valor de un `<input>`. Ahora exige
  el formulario que envía el registro y un botón Register visible dentro de él, sea `<button>` o `<input>`. Pasa en las dos imágenes y,
  con `E3.4`, falla en las dos: ese experimento abre el inicio de sesión, que tiene un enlace "Register" y pasaba la aserción anterior.
- Los 11 FAIL conocidos siguen fallando en 26.8.4.

## Cambios para usar la imagen publicada

- El IdP de S4 usa `KC_DB=dev-file`: la imagen publicada trae `KC_DB=postgres` y el IdP corre con su H2.
- Desde KC-04 las imágenes auxiliares llevan tag y digest, y Testcontainers no las reconocía como `postgres`: las suites no arrancaban.
- `Req00KeycloakImageTest` compara la versión con la de `versions.env`, no con `999.0.0-SNAPSHOT` (aprobado por Juan).

## Smoke de PR

Límite: 8 minutos, acordado con Juan. 11 casos sin FAIL conocidos: D1, D2, D3, D5, D6, D10, D11, D15, M1, M4 y M5. Tardó 83 s en local y entre 3 min 6 s y 3 min 27 s en GitHub (3 corridas; el job completo, con la construcción de la imagen). Con `E1.2` inyectado falla D3 (exit 1).
Una corrida cortada con 4 contenedores vivos terminó en exit 2 y no dejó nada.

## Caso por caso

| Suite | Caso | `d22c7c58` | 26.8.4 | Causa o defecto |
|---|---|---|---|---|
| S1 | D1 | PASS | PASS |  |
| S1 | D2 | PASS | PASS |  |
| S1 | D3 | PASS | PASS |  |
| S1 | D4 | FAIL | FAIL | `D2-H1` |
| S1 | D5 | PASS | PASS |  |
| S1 | D6 | PASS | PASS |  |
| S1 | D7 | FAIL | FAIL | `D2-H1` |
| S1 | D8 | FAIL | FAIL | `D2-H1` |
| S1 | D9 | FAIL | FAIL | `D2-H1` |
| S1 | D10 | PASS | PASS |  |
| S1 | D11 | PASS | PASS |  |
| S1 | D12 | FAIL | FAIL | `D2-H2` |
| S1 | D13 | FAIL | FAIL | `D2-H3` |
| S1 | D14[bd_caida] | PASS | PASS |  |
| S1 | D14[reset_peer] | PASS | PASS |  |
| S1 | D15 | PASS | PASS |  |
| S3 | M1 | PASS | PASS |  |
| S3 | M2 | PASS | PASS |  |
| S3 | M3 | PASS | PASS | Fallaba por cómo observaba la **prueba**; corregida |
| S3 | M4 | PASS | PASS |  |
| S3 | M5 | PASS | PASS |  |
| S3 | M6[conexion_cortada] | PASS | PASS |  |
| S3 | M6[no_esta] | PASS | PASS |  |
| S3 | M6[rechaza] | PASS | PASS |  |
| S3 | M7 | PASS | PASS |  |
| S3 | M8 | FAIL | FAIL | `D2-H4`, `D2-H5` |
| S4 | I1 | PASS | PASS |  |
| S4 | I2 | PASS | PASS |  |
| S4 | I3 | FAIL | FAIL | `D2-H6` |
| S4 | I4 | PASS | PASS |  |
| S4 | I5 | PASS | PASS |  |
| S4 | I6 | PASS | PASS |  |
| S4 | I7 | FAIL | FAIL | `D2-H7` |
| S2 | A1 | PASS | FAIL | **Versión** (`D2-V1`) |
| S2 | A2 | PASS | PASS |  |
| S2 | A3 | PASS | PASS |  |
| S2 | C1 | PASS | PASS |  |
| S2 | C1b | PASS | PASS |  |
| S2 | C2 | PASS | PASS |  |
| S2 | C3 | PASS | PASS |  |
| S2 | C4 | PASS | PASS |  |
| S2 | C4b | PASS | PASS |  |
| S2 | C5 | PASS | PASS |  |
| S2 | C5b | PASS | PASS |  |
| S2 | C6 | PASS | PASS |  |
| S2 | C6b | PASS | PASS |  |
| S2 | C7 | PASS | PASS |  |
| S2 | C7b | PASS | PASS |  |
| S2 | C8 | PASS | PASS |  |
| Flujos | B1 | FAIL | FAIL | `D2-H9` |
| Flujos | B2 | PASS | PASS |  |
| Flujos | B3 | PASS | PASS |  |
| Flujos | B4 | FAIL | FAIL | `D2-H9` |
| Flujos | B5 | PASS | PASS |  |
