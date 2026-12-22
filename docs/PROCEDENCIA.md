# Procedencia

Este repo arranca sin historial (D2). Cada origen entra como una foto tomada con `git archive` de un commit fijo; los originales
quedan de solo lectura, fuera del control de versiones de este repo.

## Plataforma → `platform/`

| | |
|---|---|
| Origen | `devops-grupo-3` |
| Commit | `b991b3fe84ad0052952ac2cc1aa5042ad84f3c13` (rama `feat/testeo_1`, 2026-11-06): `origin/main` (`1df40b3`) más un commit de documentación |
| Importado | 2026-12-21 (KC-01), con `git archive b991b3f` |
| Excepción | `gameday/registro-20261107.log` (el GameDay real, 2026-11-07) y la línea final de `gameday/registro-20261106.log` salen de la copia de trabajo: no estaban en ningún commit |

**Reorganización** (rutas relativas a `platform/`, salvo las de la raíz):

| Origen | Destino |
|---|---|
| `Dockerfile`, `.dockerignore` | `image/` (contexto de build del compose y de Terraform) |
| `docker-compose.yml`, `.env.example`, `README.md` | `platform/` |
| `terraform/`, `observability/` | sin cambios dentro de `platform/` |
| `scripts/*.ps1`, `docs/DESPLIEGUE.md`, `docs/OPERACION.md` | `deploy/` |
| `gameday/`, `docs/GAMEDAY.md`, `docs/PRE-MORTEM.md` | `gameday/` |
| `.github/workflows/*.yml` | `legacy-workflows/`, inactivos; borrados en KC-07: los reemplaza `.github/workflows/ci.yml` (`deploy.yml` no vuelve, D4) |
| `.trivyignore`, `.yamllint.yml` | raíz del repo |
| `.gitattributes`, `.gitignore` | fusionados en los de la raíz |

**Qué cambió al importar:** solo rutas (contexto de build, enlaces y comandos de la documentación) y la limpieza de nombres (D5):
la lista de participantes del Pre-Mortem pasa a roles y se quita la línea de autoría del README. Los enlaces de las alertas al
repo original (`runbook_url`) no se tocaron en la importación, porque las
pruebas de promtool los verifican; pasaron a este repo después de KC-07.

**Qué quedó por fuera:** nada de lo versionado en el commit. No entran los archivos ignorados del origen (`.env`, `.terraform/`,
estado de Terraform, respaldos).

## Verificación → `verification/`

| | |
|---|---|
| Origen | `team-f-sq-2026` |
| Commit | `557d70f2916b3f723748f2ddd34022fcd6c5d4e4` (rama `entregable-4`, 2026-12-16): 23 commits por delante de `main` |
| Importado | 2026-12-21 (KC-02), con `git archive 557d70f2 delivery1 delivery2 delivery3 delivery4 README.md` |

| Origen | Destino |
|---|---|
| `delivery1/` | `verification/component/` (D1) |
| `delivery2/` | `verification/integration/` (D2) |
| `delivery3/` | `verification/system/` (D3) |
| `delivery4/` | `verification/quality/` (D4) |
| `README.md` | `verification/README.md` |
| diff `0237b211..557d70f2` sobre `keycloak/` | `verification/component/patches/keycloak-tests.patch` (8 archivos) |

**Qué quedó por fuera:**

- `keycloak/` (13 528 archivos de código de Keycloak). Se descarga con `scripts/fetch-keycloak.sh <commit> [rutas]` a
  `.keycloak/src` (ignorada), que además aplica el parche. Las entregas usaron `d22c7c587818ecf3517c349e9efa199b24623bbe`;
  el parche aplica limpio sobre ese commit de upstream.
- Del parche sale `rest/admin-v2/services/${maven.multiModuleProjectDirectory}/js/libs/keycloak-admin-client/openapi.json`:
  es una salida de Maven escrita en una ruta con la propiedad sin resolver, no un cambio del equipo.
- `results/` de las cuatro entregas (corridas), `delivery1/evidence/_obsoleto/`, los enunciados y laboratorios del curso
  (`docs/[SQ_2026ii]*.pdf`), los PDF finales `team-F-p*.pdf`, las referencias `docs/[REFERENCIA]*`, la presentación
  `team-F-p3-presentacion.pptx` y su archivo temporal `~$…pptx`, los activos de la universidad (`delivery3/assets/`: escudo y
  fuentes), `.serena/` y `video/`.
- Cachés versionadas por error en el origen: `delivery1/scripts/__pycache__/` y
  `delivery2/contracts/consumer/node_modules/.vite/`.

**Qué cambió al importar:**

- Limpieza de nombres (D5): integrantes y profesores salen; quienes hicieron QS-1/QS-2 y QS-3 quedan como *integrante A* e
  *integrante B*, también en nombres de archivo (`REQ-01-integrante-a.md`, `REQ-02-integrante-b.md`) y enlaces.
- Rutas: `../keycloak` pasa a `${KEYCLOAK_SRC:-<repo>/.keycloak/src}`; `deliveryN/` a `verification/<nivel>/`; la ruta interna
  de los contenedores de D2, `/workspace/delivery2`, a `/workspace/integration`. Los scripts de experimentos que comparaban
  `keycloak/` contra el `HEAD` del repo del equipo ahora lo hacen contra el `HEAD` de `.keycloak/src` (el parche queda
  commiteado allí como línea base). `scripts/check-paths.sh` falla si vuelve una ruta vieja.
- Los generadores de los PDF y la presentación del curso (`generar-pdf.py`, `generar-pptx.py`) se conservan, pero no corren
  sin los activos que quedaron por fuera.

**Corridas citadas en la evidencia.** No se suben: se quedan en el origen, porque trazas y logs pueden traer tokens, rutas
locales o nombres. Publicar alguna es una decisión aparte de Juan. Los enlaces a `results/…` de los documentos importados
apuntan a estas carpetas del origen:

**`component/`** (en el origen, `delivery1/results/`):

`20261130-201951/resumen.txt` `experiments/.lock` `experiments/_resumen-ejecucion.txt` `experiments/FX-9.txt` `experiments/FX-n.txt` `experiments/mutacion-esquema-aceptados.txt` `experiments/verificacion-produccion-intacta.txt` `jacoco-antes/resumen-alcance.md` `jacoco-despues/resumen-alcance.md` `latest/resumen.txt` `latest/ui-junit.xml` `pit-despues/sobrevivientes-antes-y-quien-los-mata.md` `pit-matriz/mutations.xml` `surefire/TEST-`

**`integration/`** (en el origen, `delivery2/results/`):

`20261201-182935/flujos` `20261201-190519/flujos` `20261201-193625/cobertura.md` `20261201-193625/flujos` `20261201-193625/resumen.txt` `20261201-193625/s4` `20261201-194602/s4-E4.2` `flujos/20261201-182030` `flujos/20261201-182339-E5.1` `flujos/20261201-192251-E4.1` `flujos/20261201-192419-E1.7` `flujos/matriz-experimentos.txt` `req-00/build-dist` `req-00/build-dist-intento1-crlf.log` `req-00/imagen-y-arranque` `req-00/imagen-y-arranque.log` `req-01/build-imagen-it-intento1-libatomic.log` `req-01/busqueda-hosts-puertos.txt` `req-01/control-interrupcion-ryuk.txt` `req-01/control-negativo-host-localhost.log` `req-01/smoke-primera-corrida.log` `req05/20261201-163206` `req05/20261201-163618` `req05/20261201-163946-E0.1` `req-13/trazabilidad.txt` `s1/20261201-163320` `s1/20261201-163730` `s1/20261201-164034-E0.1` `s1/20261201-164251-E1.2` `s1/matriz-experimentos.txt` `s2/20261201-173912` `s2/20261201-174406` `s2/20261201-175510-E2.1` `s2/20261201-193514-E2.4` `s2/20261201-194821-E2.4` `s2/matriz-experimentos.txt` `s2-consumidor/20261201-173851` `s2-consumidor/20261201-174514` `s2-consumidor/20261201-175759-E2.3` `s2-consumidor/20261201-193518-E2.4` `s2-consumidor/matriz-experimentos.txt` `s2-consumidor/pnpm-install.log` `s3/20261201-171747` `s3/20261201-174047` `s3/20261201-174818-E3.2` `s3/matriz-experimentos.txt` `s4/20261201-173001` `s4/20261201-174157` `s4/20261201-175306-E4.2` `s4/matriz-experimentos.txt` `s4-spike/spike-canales.md`

**`system/`** (en el origen, `delivery3/results/`):

`exploratoria-20261207-191231/observaciones.json` `referencia/despliegue.log`

**`quality/`** (en el origen, `delivery4/results/`):

`base/20261212-112252` `qs-1/20261214-091102-base` `qs-1/20261214-092009-usuarios-10000` `qs-1/20261214-101300-cpu4` `qs-1/20261215-135223-cruzada-base` `qs-1/20261215-142204-cruzada-qs-2` `qs-1/20261215-152219-cruzada-qs-4` `qs-1/20261215-191007-cruzada-qs-3` `qs-1/20261215-192924-cruzada-todas` `qs-2/20261214-094440-base` `qs-2/20261214-095314-knee-point-base-lb-400` `qs-2/20261214-095642-cpu4` `qs-2/20261215-140008-cruzada-base` `qs-2/20261215-142937-cruzada-qs-2` `qs-2/20261215-153127-cruzada-qs-4` `qs-2/20261215-163834-lb-400-replicas` `qs-2/20261215-191800-cruzada-qs-3` `qs-2/20261215-193744-cruzada-todas` `qs-2/20261215-201538-knee-point-ref-base-600` `qs-2/20261215-203304-qs-2b-400-base` `qs-2/20261215-204055-qs-2b-400-cpu4` `qs-2/knee-point-cpu4.txt` `qs-2/knee-point-ref-base.txt` `qs-2/knee-point-ref-cpu4.txt` `qs-3/20261214-223443-base-ataque` `qs-3/20261214-231003-bloqueo-ataque` `qs-3/20261214-233156-bloqueo-variacion` `qs-3/20261215-103121-herramientas` `qs-3/20261215-140739-base-ataque` `qs-3/20261215-143713-base-ataque` `qs-3/20261215-150045-bloqueo-ataque` `qs-3/20261215-154012-base-ataque` `qs-3/20261215-161002-bloqueo-ataque` `qs-3/costo-con-bloqueo` `qs-3/costo-sin-bloqueo` `qs-3/zap` `qs-4/20261212-123057-base-qs-4-metricas` `qs-4/20261212-124045-replicas-qs-4-metricas` `qs-4/20261212-130147-replicas-qs-4-metricas` `qs-4/20261212-131044-replicas-qs-4-log-json` `qs-4/20261215-145018-base-qs-4-metricas` `qs-4/20261215-151400-base-qs-4-metricas` `qs-4/20261215-155433-replicas-qs-4-metricas` `qs-4/20261215-162527-replicas-qs-4-metricas` `qs-5/20261212-132853-portal-b2b-guia` `qs-5/20261212-132955-portal-b2b-propio` `qs-5/20261212-133058-portal-b2b-scope` `qs-5/20261212-133200-facturacion-propio` `qs-5/20261215-145512-cruzada-qs-2` `qs-5/20261215-151907-cruzada-qs-3` `qs-5/20261215-160325-cruzada-qs-4` `qs-5/20261215-163421-cruzada-todas` `qs-6/20261212-122227-ensayo-1` `qs-6/20261212-122537-ensayo-2-bd-existente` `qs-6/20261212-122826-ensayo-2-bd-nueva` `qs-6/20261212-123049-tactica` `qs-6/20261215-145603-cruzada-qs-2` `qs-6/20261215-152004-cruzada-qs-3` `qs-6/20261215-160427-cruzada-qs-4` `qs-6/20261215-163533-cruzada-todas` `regresion/20261212-112346` `regresion/20261212-122232` `regresion/20261212-122832` `regresion/20261212-133204` `regresion/20261212-133356` `regresion/20261214-102220` `regresion/20261215-112305` `regresion/20261215-142124` `regresion/20261215-145806` `regresion/20261215-192647` `regresion/20261215-192832` `regresion/20261215-194658`

## Reescritura del historial (2026-12-22)

La revisión de la tanda 01 encontró una cuenta de GitHub de un tercero en los enlaces a corridas de siete documentos importados de
`team-f-sq-2026` (D5). Se reescribió todo el historial con `git filter-repo`: cada enlace a una corrida o archivo del repo del equipo
pasó a la ruta en el origen en texto plano (por ejemplo, ``corrida (`delivery4/results/qs-1/…`)``), y las menciones al repo, a
`` `team-f-sq-2026` ``. Esas corridas no se publican (ver arriba).

- Los SHA cambiaron. El repo anterior se renombró `keycloak-e2e-archivo` (privado; conserva los PR #1 a #7) y este se creó de
  nuevo solo con el historial limpio. Hay un respaldo espejo fuera de la carpeta de proyectos.
- La búsqueda de nombres usa ahora una lista (no versionada) con los autores, committers y correos del `git log` de los dos
  orígenes, los dueños de URLs de GitHub y los nombres de los documentos, con límites de palabra.

