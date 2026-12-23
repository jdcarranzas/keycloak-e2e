# KC-12 · Escenarios de calidad en Keycloak 26.8.4

Fecha: 2026-12-22. Escenarios, umbrales e hipótesis: [R8](../../../docs/historias/tanda-02.md#r8--medición-de-los-escenarios-de-calidad),
registrados antes de medir. Imagen publicada, digest `sha256:9d4749cd1b00fde63e25185e202f4706467d98884a0c6ee1d60414fad4206cd2`.

**Las cifras comparan configuraciones en esta máquina (32 CPU, 43,6 GiB para Docker); no prometen capacidad.** Se midió de a un bloque
a la vez, con la carga revisada antes de cada uno. Las corridas completas no se versionan.

- **Entrega:** `d22c7c58`, compose de D4, 12 al 15 de diciembre ([D4](team-F-p4-es.md)).
- **Compose:** 26.8.4 en el mismo compose, con una instancia de 2 vCPU.
- **`platform/`:** 26.8.4 con Terraform, dos réplicas de 2 vCPU detrás de HAProxy.

## Resultados

p95 en ms: las tres repeticiones → **mediana**. "Errores" son los de servidor, en el mismo orden. Umbral de QS-1 y QS-2: p95 < 250 ms y
errores < 0,1 %.

| Escenario | Entrega | Compose | `platform/` | Veredicto en 26.8.4 |
|---|---|---|---|---|
| QS-1 (20 usuarios) | 28,8 · 30,8 · 28,5 → **28,8**; errores 0 % | 32,6 · 35,3 · 33,8 → **33,8**; errores 0 % | 40,8 · 42,9 · 41,1 → **41,1**; errores 0 % | PASS en los dos |
| QS-2 (200) | 21,7 · 18,6 · 19,8 → **19,8**; errores 0 % | 63,9 · 53,7 · 72,3 → **63,9**; errores 0 % | 30,0 · 30,4 · 28,8 → **30,0**; errores 0 % | PASS en los dos |
| QS-2b (400) | 1.085,9 · 1.024,7 · 917,9 → **1.024,7**; errores 0 % | 2.317,9 · 1.993,9 · 2.513,4 → **2.317,9**; errores 8,8 · 2,3 · 7,0 % → 7,0 % | 1.825,4 · 742,1 · 566,7 → **742,1**; errores 0 % | FAIL en los dos |
| 600 usuarios, informativa, una corrida | 3.168,6; errores 24,0 % | 4.366,1; errores 43,7 % | 2.595,5; errores 0 % | Sin veredicto |
| QS-3 por defecto (logins del atacante) | 1 · 1 · 1 | No medido | 1 · 1 · 1, en el intento 50 | FAIL en `platform/` |
| QS-3 con bloqueo | 0 · 0 · 0 | No medido | 0 · 0 · 0 | PASS en `platform/` |
| QS-4 (logins fallidos) | Base 30 · 31 · 31: FAIL. Dos réplicas 0 · 0 · 0: PASS | No medido | No medido | **INCONCLUSO** |
| QS-5, vía de la guía (una corrida) | FAIL: 2 cambios en el *token* de `sq-login` | FAIL: 2 cambios | No medido | FAIL en compose |
| QS-5, *mapper* propio (una corrida) | PASS: 0 cambios | PASS: 0 cambios, 3 de 3 datos, 2 objetos | No medido | PASS en compose |
| QS-6, ensayo 1 (una corrida) | PASS: 1 archivo, 1 módulo, 4 de 4 | PASS: 1 archivo, 1 módulo, 4 de 4 | No aplica | PASS |
| QS-6b, campo nuevo (una corrida) | FAIL: 9 archivos, 5 módulos | FAIL: 9 archivos, 5 módulos | No aplica | FAIL |
| QS-6, dato como atributo (una corrida) | PASS: 4 de 4 | 256 caracteres → 500 | No aplica | Sin diagnosticar; pasa a KC-13 |

- **QS-3 en compose** no se midió por la regla de R8: `platform/` dio el resultado de la hipótesis.
- **QS-4:** `deploy.ps1` descarga la imagen antes de desplegar y GHCR respondió `unauthorized` (el paquete es privado y no había sesión).
  Se detuvo sin crear nada: no dice nada de Keycloak ni de la plataforma.
- **QS-6:** en 26.8.4 no se volvieron a correr las pruebas existentes de Keycloak; se contaron archivos y módulos, y se probaron los casos.
- **QS-2b en `platform/`** varía mucho: la primera repetición es unas tres veces la última. No se investigó la causa.

## Hallazgos de D4 en 26.8.4

- **D4-H1 aparece en compose con 400 y con 600 usuarios.** El chequeo de HAProxy vence a 1 s, saca la única instancia y contesta 503:
  1.487, 728 y 1.507 respuestas en las tres repeticiones de 400, y 7.185 en la de 600. **En `platform/` no hubo ningún 503** ni salió
  ninguna réplica. Ahí cambian a la vez las réplicas, los límites y el chequeo: no se sabe cuál lo evita.
- **D4-H2 se repite en compose:** seguir la guía cambia el *claim* `organization` de `sq-login`.
- **D4-H4 se repite con una compilación propia de 26.8.4:** sobre una BD existente arranca sana y crear una organización da 500; sobre una
  BD nueva, los casos pasan. No es un defecto entre versiones publicadas.

## Hipótesis de R8

| Hipótesis | Resultado |
|---|---|
| QS-1 y QS-2: PASS en los dos entornos | Se cumplió |
| QS-2b: FAIL por p95 en los dos; en `platform/`, sin 503 | Se cumplió. No previó los 503 de compose con 400 usuarios |
| 600 usuarios: D4-H1 en compose; en `platform/`, p95 alto sin sacar réplicas | Se cumplió, con una corrida por entorno |
| QS-3: FAIL por defecto y PASS con bloqueo | Se cumplió |
| QS-4: FAIL en al menos una repetición | Sin comprobar |
| QS-5: guía FAIL y *mapper* propio PASS | Se cumplió en compose; sin comprobar en `platform/` |
| QS-6: ensayo 1 PASS, QS-6b FAIL y D4-H4 se repite | Se cumplió |
| QS-6: dato como atributo PASS | **No se cumplió** |

## Controles con `d22c7c58`, agregados después de ver resultados

No estaban en R8. Se agregaron **después de ver** que compose daba cifras más altas que la entrega, para saber si era la versión. Es la imagen
de la entrega en el mismo compose y el mismo día; son un diagnóstico, no un veredicto.

| Usuarios | p95 (ms) | Errores |
|---|---|---|
| 200 | 37,1 · 74,2 · 65,7 → **65,7** | 0 % |
| 400 | 2.285,0 · 2.801,8 · 2.388,4 → **2.388,4** | 5,1 · 11,8 · 9,4 % → 9,4 % |

La imagen de la entrega dio ese día cifras parecidas a las de 26.8.4. La diferencia con la entrega no se le puede atribuir a la versión, y las
cifras de fechas distintas no son comparables entre sí.

## Qué falta

QS-4 y QS-5 en `platform/`, y el diagnóstico del atributo de QS-6. Pasan a [KC-13](../../../docs/historias/tanda-02.md).
