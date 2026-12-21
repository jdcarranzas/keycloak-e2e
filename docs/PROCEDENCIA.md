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
| `.github/workflows/*.yml` | `legacy-workflows/`, inactivos hasta KC-07 (D4) |
| `.trivyignore`, `.yamllint.yml` | raíz del repo |
| `.gitattributes`, `.gitignore` | fusionados en los de la raíz |

**Qué cambió al importar:** solo rutas (contexto de build, enlaces y comandos de la documentación) y la limpieza de nombres (D5):
la lista de participantes del Pre-Mortem pasa a roles y se quita la línea de autoría del README. Los enlaces de las alertas al
repo original (`runbook_url`) no se tocaron, porque las pruebas de promtool los verifican.

**Qué quedó por fuera:** nada de lo versionado en el commit. No entran los archivos ignorados del origen (`.env`, `.terraform/`,
estado de Terraform, respaldos).

## Verificación → `verification/`

Pendiente: KC-02.
