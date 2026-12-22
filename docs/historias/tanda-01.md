# Tanda 01 · Un repo, una versión y un CI

**Estado:** cerrada (2026-12-22). Los PRs de KC-01 a KC-06, #1 a #7, están en el repo archivado `keycloak-e2e-archivo` (privado): el
historial se reescribió por D5 (ver `docs/PROCEDENCIA.md`) y este repo nació de nuevo con el historial limpio. KC-07 usa `infra.yml` de `ci-standard` v1.2.0 (CS-09).
Las decisiones D1–D6 están cerradas, abajo.

**Objetivo de la tanda:** al cerrarla, existe un repo `keycloak-e2e` con la plataforma y la verificación importadas, sin el código
de Keycloak ni las corridas viejas; una sola fuente de versiones; y el `ci.yml` corto que llama a `ci-standard` con
`profile: service` y pasa los 10 gates. El sistema desplegado no cambia de comportamiento.

**Línea base (leída el 2026-12-21; no se ejecutó ninguna suite):**

| | Plataforma (`devops-grupo-3`) | Verificación (`team-f-sq-2026`) |
|---|---|---|
| Commit | `b991b3f` (`feat/testeo_1`): `origin/main` (`1df40b3`) más un commit de documentación | `557d70f2` (`entregable-4`): 23 commits por delante de `main` |
| Keycloak | `26.8.0` oficial, optimizada en el `Dockerfile` | `999.0.0-SNAPSHOT`, compilada desde `d22c7c58` |
| Tamaño | 73 archivos | 16 625 archivos; 13 528 son código de Keycloak. `.git` de 103 MB |
| Lo propio | todo | ~324 archivos y ~5 MB sin corridas ni PDF; en `keycloak/`, 9 archivos cambiados |
| Verificación | 12 políticas OPA con 12 tests, 10 alertas con pruebas de promtool | D1 114/114 · D2 59 PASS y 12 FAIL · D3 56 PASS y 1 FAIL · D4 6 escenarios |
| CI | 4 workflows, acciones fijadas por tag | ninguno |

Orden obligatorio: KC-01 → KC-02 → KC-03 → KC-04 → KC-05 → KC-06 → KC-07. KC-07 necesita además CS-09.

---

## KC-01 · Repo nuevo con la plataforma importada

**Como** dueño del portafolio, **quiero** un repo nuevo que parta de la plataforma, **para** consolidar sin tocar lo que se entregó.

**Criterios de aceptación**
- [x] `git init` en `keycloak-e2e/`; `.gitignore` incluye `/devops-grupo-3/` y `/team-f-sq-2026/`. Los dos originales quedan igual.
- [x] `platform/` sale de `git archive b991b3f`, reorganizada según `CLAUDE.md`; rutas de compose, Terraform, scripts y docs
      actualizadas.
- [x] `gameday/registro-20261107.log` (el GameDay real) se importa desde la copia de trabajo: **hoy no está en ningún commit**.
      También el cambio local de `registro-20261106.log`.
- [x] `docs/PROCEDENCIA.md`: commit y fecha de cada origen y qué se dejó por fuera, sin nombres ni cuentas de terceros (D5).
- [x] **La limpieza de nombres (D5) se hace antes del primer commit de la importación**, también en nombres de archivo y enlaces. Lo que
      entra al historial ya no sale con un commit posterior.
- [x] `terraform validate`, `conftest verify`, `promtool test rules` y `docker compose config` dan lo mismo que en el origen.
- [x] `.gitattributes` con `* text=auto eol=lf` y binarios marcados.

**Fuera de alcance:** cambiar recursos, reglas o alertas. **Depende de:** —.

**Cierre:** PR #1.

---

## KC-02 · Importar la verificación sin el código de Keycloak

**Como** desarrollador, **quiero** solo lo que escribió el equipo, **para** que el repo se pueda clonar y leer.

**Criterios de aceptación**
- [x] `verification/{component,integration,system,quality}/` salen de `git archive 557d70f2` de `delivery1..4`.
- [x] No entran: `keycloak/`, `results/`, `evidence/_obsoleto/`, enunciados y laboratorios del curso, `.serena/`, `~$*.pptx`, el
      video ni los activos de la universidad.
- [x] `component/patches/keycloak-tests.patch` contiene el diff `0237b211..557d70f2` sobre `keycloak/` (9 archivos). Se revisa si
      el cambio de `openapi.json` es propio o generado; si es generado, sale.
- [x] `scripts/fetch-keycloak.sh <commit>` descarga solo las rutas necesarias a una carpeta ignorada y aplica el parche. Lo usan D1,
      el lado consumidor de D2, el experimento E1.2 de D3 y QS-6 de D4.
- [x] **La limpieza de nombres (D5) se hace antes del primer commit de la importación**, también en nombres de archivo y enlaces. Lo que
      entra al historial ya no sale con un commit posterior.
- [x] Ninguna ruta `../keycloak`, `../delivery` ni `/delivery` queda en scripts ni compose (chequeo en `just check`).
- [x] `docs/PROCEDENCIA.md` lista las corridas citadas en `evidence/`. No se suben: se quedan en el origen, porque trazas y logs
      pueden traer tokens, rutas locales o nombres. Publicar alguna es una decisión aparte de Juan.

**Fuera de alcance:** correr las suites contra otra versión (tanda 02). **Depende de:** KC-01.

**Cierre:** PR #2. El parche tiene 8 archivos: `openapi.json` es generado y quedó fuera. Las suites no se corrieron (tanda 02).

---

## KC-03 · Higiene, licencia, créditos y README en inglés

**Como** visitante, **quiero** entender en un minuto qué es, quién lo hizo y cómo correrlo, **para** confiar en lo que veo.

**Criterios de aceptación**
- [x] `README.md` en inglés: **What it is · Why · How to run · How it's tested · Project status**, con el diagrama de punta a punta.
- [x] Sección *My role* según D5: proyectos de curso en equipo, mayor parte de Juan. Los escenarios de rendimiento, escalabilidad y
      seguridad (QS-1 a QS-3) se señalan como hechos por compañeros, sin nombrarlos.
- [x] Cero nombres, correos o cuentas de terceros en archivos, nombres de archivo y **todo el historial**. Búsqueda con una
      lista que **no se versiona**; el PR reporta solo el conteo. Los documentos se redactan por rol ("integrante A").
- [x] `NOTICE` para lo derivado de Keycloak (Apache-2.0). **Sin `LICENSE` propia:** no se puede licenciar código de otros sin su
      acuerdo; se anota en el README.
- [x] gitleaks sin hallazgos en **todo el historial** del repo nuevo. Las credenciales de prueba se permiten una por una, con motivo.
- [x] Ningún archivo versionado > 5 MB.
- [x] `.trivyignore`: la excepción de CVE-2026-114406 tenía revisión el **2026-11-11** y está vencida. Se elimina, o se renueva con
      nueva evidencia y fecha.

**Depende de:** KC-02.

**Cierre:** PR #3. CVE-2026-114406 renovada con evidencia, revisión 2027-01-21.

**Corrección (2026-12-22):** la casilla de cero nombres se marcó mal. La lista se armó con los nombres de los documentos y no
incluyó los autores y correos del `git log` de los orígenes ni los dueños de URLs de GitHub: una cuenta de un tercero quedó en 81
lugares de 7 archivos y en el historial. Se rehízo la lista con esas fuentes, se reescribió el historial con `git filter-repo`
(enlaces → ruta de la corrida en texto plano) y el repo se recreó; el anterior se archivó. Verificado en un clon nuevo: 0.

---

## KC-04 · Una sola fuente de versiones

**Como** desarrollador, **quiero** cambiar la versión de Keycloak en un solo lugar, **para** que lo probado y lo desplegado no se
separen.

**Criterios de aceptación**
- [x] `versions.env` con versión y digest de Keycloak, PostgreSQL, HAProxy, Mailpit, Toxiproxy, k6, ZAP, Trivy y observabilidad.
- [x] Lo leen el `Dockerfile`, los compose, Terraform, `KeycloakImage.java` y los scripts. Un chequeo falla si aparece otra versión
      escrita a mano.
- [x] `KeycloakImage.java` recibe la imagen por variable de entorno (hoy es una constante y la compila si falta).
- [x] Bases del `Dockerfile` fijadas por digest (hoy, solo por tag).
- [x] ADR-0001: Keycloak `26.8.0` en todo el repo y qué pasa con las cifras de `d22c7c58` (D3).

**Depende de:** KC-03.

**Cierre:** PR #4. Las suites siguen en el build histórico (`KEYCLOAK_LEGACY_*`) hasta la tanda 02 (ADR-0001, transición). Las
imágenes de la plataforma quedan solo con tag para no reemplazar contenedores desplegados.

---

## KC-05 · `justfile`, formato y lint de todos los lenguajes

**Como** desarrollador, **quiero** un solo comando, **para** saber si rompí algo sin recordar diez herramientas.

**Criterios de aceptación**
- [x] `just check` corre las etapas 1–6 en Windows y Linux; las herramientas van en contenedores con versión fija.
- [x] `format`: `terraform fmt`, ruff, Spotless o equivalente para Java, Prettier para JS. Un commit mecánico en
      `.git-blame-ignore-revs`.
- [x] `lint`: hadolint, yamllint, TFLint, Checkov, shellcheck, PSScriptAnalyzer, ruff.
- [x] `types`: `terraform validate`, compilación de los tests Java, pyright básico.
- [x] Nada se silencia en bloque: cada excepción lleva motivo.

**Depende de:** KC-04.

**Cierre:** PR #5 (merge commit, para conservar el commit mecánico `8f860e6`). `component/tests/java` no se formatea: es copia
idéntica de lo que aplica el parche.

---

## KC-06 · `just test` y `just regression` deterministas

**Como** revisor, **quiero** una red rápida que no dependa del hardware, **para** exigirla en cada PR.

**Criterios de aceptación**
- [x] `test`: `conftest verify`, `promtool test rules` y contrato consumidor de D2, con salida JUnit para que `metrics` los cuente.
- [x] Cada una de las 10 alertas tiene al menos un caso que la dispara. Hoy no aparecen en las pruebas
      `KeycloakDisponibilidadBurnRateLento`, `KeycloakLatenciaBurnRateLento` ni `KeycloakPresupuestoErrorAgotado`.
- [x] `regression`: `terraform plan` de dev y prod contra las políticas OPA, `amtool`, Loki, Alloy y JSON del dashboard.
- [x] Prueba negativa: un plan con un puerto publicado de más y una regla rota hacen fallar el comando.
- [x] Escribe `metrics.extra.json` con políticas, alertas y casos por nivel.

**Depende de:** KC-05.

**Cierre:** PR #6. H-8 (C-T de D2) es fallo esperado estricto. "Casos por nivel" se leyó como los niveles de esta red; los
de D1–D4 llegan en la tanda 02. Linux sin root verificado aquí.

---

## KC-07 · Adopción de `ci-standard` con `infra.yml`

**Como** dueño del portafolio, **quiero** el mismo pipeline que en los demás repos, **para** que la página lea sus métricas igual.

**Criterios de aceptación**
- [x] `.github/workflows/ci.yml` corto, `profile: service`, `permissions: { contents: read, packages: write }`.
- [ ] Reemplaza `ci.yml`, `terraform.yml` y `observability.yml`; una tabla en el PR muestra a qué gate fue cada paso y que no se
      perdió ninguno.
- [x] `deploy.yml` **no** se importa como workflow activo (D4). El repo nuevo no registra runners propios.
- [x] Gates 1–8 y `metrics` en verde en el PR; `publish` sube la imagen a GHCR por SHA al fusionar.
- [x] Artefacto `portfolio-metrics` válido, con `image` y `extra`.

**Depende de:** KC-06, CS-09.

**Cierre:** PR #4 (CI) y PR #6 (`prod` usa la imagen de este repo). Primera imagen publicada:
`ghcr.io/jdcarranzas/keycloak-e2e:9721d5e8fcb762347c36c47a5c6d08e5011c93a5`,
digest `sha256:9d4749cd1b00fde63e25185e202f4706467d98884a0c6ee1d60414fad4206cd2`
([run](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51061008814)). Una regla de alerta rota hizo fallar `test`.

La segunda casilla queda abierta: la tabla está en el PR #4 y ningún gate que bloqueaba se perdió, pero dos pasos informativos no
se trasladaron: el reporte completo de Trivy (HIGH o menores) y los logs del plan como artefactos.

---

## Decisiones (2026-12-21, Juan)

- **D1 · Repo nuevo** `jdcarranzas/keycloak-e2e`, perfil service. Se crea **privado**; Juan lo hace público después de revisar KC-03.
- **D2 · Desde cero, sin historial.** Se importa una foto de cada origen con su procedencia (commit y fecha).
- **D3 · Keycloak `26.8.4` oficial en todo** (2026-12-22, [ADR-0002](../adr/0002-keycloak-26-8-4.md)): `26.8.0` tenía la CVE
  crítica CVE-2026-114938 con corrección y aún no había mediciones sobre ella. Digest del índice en quay.io:
  `sha256:787cf57bff6f1b363a17e15bb87e08b9807159c67c22dc643cf794b740157504`. Las cifras medidas en `d22c7c58` son históricas.
  *(Decisión original del 2026-12-21: `26.8.0`, digest `sha256:27b3230f…`; ver ADR-0001.)*
- **D4 · Sin despliegue automático al equipo de Juan** ni runners propios. Lo reemplaza el despliegue efímero (KC-14); `prod` local se
  aplica a mano.
- **D5 · Se publica el trabajo, sin nombres de terceros.** El repo no contiene nombres, correos ni cuentas de otros integrantes. El
  README dice que nació de dos proyectos de curso en equipo, que Juan escribió la mayor parte y que algunas piezas son de
  compañeros. Medido por la primera versión de cada archivo: 73 de 73 en la plataforma y 311 de 355 en la verificación (sin
  corridas ni código de Keycloak). Esta es la nota explícita que pide el estándar para apartarse de `STANDARD.md` §10.
- **D6 · Las dos entregas ya están calificadas.** Los originales igual quedan de solo lectura, como archivo.

## Prerrequisito · CS-09 · `infra.yml` (borrador para `ci-standard`, tanda 04, v1.2.0)

**Como** dueño de un repo de infraestructura, **quiero** un workflow reutilizable con los mismos 10 jobs, **para** adoptar el
estándar aunque el repo no sea de Python.

- [ ] `workflow_call` con los nombres de job fijos. Cada gate de código llama a una receta del repo (`just format`, `lint`, `types`,
      `test`, `regression`); `hygiene`, `build`, `scan`, `publish` y `metrics` son los de `python.yml`.
- [ ] `quality.tests` suma varios JUnit. `quality.coverage` se omite: no aplica a infraestructura y el esquema ya lo permite.
- [ ] `scan` acepta un `.trivyignore` del repo y falla si una excepción no tiene fecha de revisión o está vencida.
- [ ] Fixtures: uno que pasa y uno que falla por gate. `python.yml` no cambia.
- [ ] `STANDARD.md` §2: las filas "Keycloak plataforma" y "Keycloak verificación" pasan a ser una, `keycloak-e2e` (service).
- [ ] `CHANGELOG.md`, tag `v1.2.0` y `v1` movido.
