# KC-10 · Suite de componente sobre las fuentes de 26.8.4

Medido el 2026-12-22 en Windows 11 con Docker Desktop (32 CPU), con `just verify-component`.

**Qué se probó:** el **código fuente del tag 26.8.4** de Keycloak (commit `25276dfe`), **no la imagen publicada**. Esa la prueban
KC-08 y KC-09. Solo se compila `services`; los demás módulos son los artefactos oficiales de Maven Central (ADR-0003). El tier de
datos usa el esquema que crea la imagen oficial `quay.io/keycloak/keycloak:26.8.4`, la base de la publicada.

**La columna `d22c7c58` es la de la entrega** (2026-11-30); no se repitió aquí.

| Tier | `d22c7c58` (entrega) | 26.8.4 | Duración en 26.8.4 |
|---|---|---|---|
| Datos (SQL) | 42 / 42 | 42 / 42 | 28 s, con la creación del esquema |
| Lógica (JUnit) | 25 / 25 | 25 / 25 | 359 s los tres: compilar, probar, JaCoCo y PIT |
| API (JUnit) | 35 / 35 | 35 / 35, más `EX-5.7` | (en la fila anterior) |
| UI (vitest) | 12 / 12 | 12 / 12 | 33 s |
| **Total** | **114 / 114** | **114 / 114 comparables + 1 nuevo** | 374 s; los tres grupos corren a la vez |

Ningún caso cambió de veredicto y ninguna aserción se tocó.

## Mutación y cobertura

Alcance de las cifras: los métodos bajo contrato (`OrganizationMemberValidator` completo; constructor, `get`, `delete` y `update` de
`OrganizationResource`; constructor, `create` y `get` de `OrganizationsResource`). No es el módulo `services` completo.

| Medida, dentro del alcance | `d22c7c58` (entrega) | 26.8.4, tests originales | 26.8.4, con `EX-5.7` |
|---|---|---|---|
| Mutantes muertos (PIT 1.30.2, `DEFAULTS`) | 61 / 62 | **61 / 63** | **62 / 63** |
| Ramas (JaCoCo) | 54 / 54 | | 54 / 54 |
| Líneas (JaCoCo) | 122 / 122 | | 123 / 123 |

- **El mutante nuevo.** En 26.8.4, `OrganizationsResource.create()` valida el alias antes de llamar al proveedor (línea 112). En
  `d22c7c58` lo validaba el proveedor, fuera del alcance. Quitar esa llamada no lo notaba ningún test, aunque la línea sí se ejecutaba.
- **`EX-5.7`** lo cubre: crear con el alias `*` da 400, no crea nada y no emite evento. Está en
  `patches/keycloak-26.8.4-tests.patch`, que solo se aplica a 26.8.4. `keycloak-tests.patch` y `tests/java` no cambian.
- **El que queda** es el equivalente de la entrega (línea 136 del validador; justificación en `adecuacion-REQ-07.md`).
- Las dos cifras de 26.8.4 salen de la misma corrida: PIT anota todos los tests que matan a cada mutante. Coinciden con una corrida
  previa hecha solo con los tests originales (61 / 63).
- **Cobertura de UI: no se midió en 26.8.4.** La cifra de la entrega (100 % de ramas y 93,9 % de sentencias en
  `DetailOrganization.tsx`) es histórica, de `d22c7c58`.
- La mutación del esquema (30 / 30 en la entrega) tampoco se repitió.

## Ajustes para 26.8.4

Todos son de compilación o de entorno; ninguno cambia lo que afirma una prueba.

| Ajuste | Motivo |
|---|---|
| No se aplican los cambios del parche a `js/pnpm-lock.yaml` y `js/apps/admin-ui/package.json` | Solo agregan `coverage-v8`, y el *lockfile* de 26.8.4 es distinto. Se usa el original de Keycloak |
| Solo se compila `services`, con los demás módulos de Maven Central | ADR-0003 |
| Proyecto, puerto y carpeta de fuentes propios | No tocar el entorno de la entrega ni las fuentes que usa `just test` |

## Fallas inyectadas

Una por tier, con los scripts de la entrega ya adaptados al runner nuevo. Todas se revirtieron y se comprobó que las fuentes quedaron
intactas.

| Tier | Script | Cambio | En rojo |
|---|---|---|---|
| Datos | `run-experiment.sh FX-1` y `verificar-runner.sh R-1` | Sin la restricción `UK_ORG_NAME` | `DT-1.1` |
| Lógica | `run-experiment.sh FX-4` | Comparación de dominio invertida | `DT-3.6`, `3.7`, `3.10`, `3.11`, `3.12`, `3.16` |
| API | `inyectar-falla.sh` con `E-A1` y `verificar-runner.sh R-3` | `delete()` sin comprobar el permiso | `DT-4.2`, `DT-4.3` |
| UI | `run-experiment.sh FX-8` | `save()` sin `try/catch` | `EX-6.2` |
| BD apagada | `verificar-runner.sh R-5` | | Tier de datos en ERROR, exit 2 |

También fallan, como deben, las reglas de Maven: una versión distinta de 26.8.4, un SNAPSHOT en la caché y un checksum que no coincide.
`FX-9` y `FX-13` ya no se pueden correr (motivo en `experiments/README.md`).

## En GitHub

`verify-component.yml`, manual y semanal (miércoles; `verify.yml` corre los lunes). No corre en PRs. Un job por grupo:

| Job | Sin caché ([51145537002](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51145537002)) | Con caché ([51146175710](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51146175710)) | Resultado |
|---|---|---|---|
| `datos` | 35 s | 44 s (no usa caché) | 42 PASS |
| `java` | 70 s | 41 s | 61 PASS; mutación 61 / 63 y 62 / 63 |
| `ui` | 57 s | 41 s | 12 PASS |

Los tiempos son de la suite, sin la descarga de las fuentes ni la preparación del job. Estas dos corridas salieron de un disparador
temporal en la rama, que se quitó antes de fusionar. Los artefactos `verify-component-*` llevan los reportes de JaCoCo y PIT con
`alcance.md`, que también aparece en el resumen de la corrida.
