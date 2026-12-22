# Verificación

Suites de las cuatro entregas del curso, importadas de `team-f-sq-2026` (ver `docs/PROCEDENCIA.md`).

| Carpeta | Nivel | Origen |
|---|---|---|
| [`component/`](component/) | D1 · componente (SQL, JUnit, vitest, mutación) | `delivery1/` |
| [`integration/`](integration/) | D2 · integración (Testcontainers, contratos) | `delivery2/` |
| [`system/`](system/) | D3 · sistema (API y UI de caja negra, experimentos) | `delivery3/` |
| [`quality/`](quality/) | D4 · atributos de calidad (QS-1 a QS-6) | `delivery4/` |

Las suites que compilan o modifican Keycloak necesitan sus fuentes:

```bash
scripts/fetch-keycloak.sh d22c7c587818ecf3517c349e9efa199b24623bbe .   # todo el árbol (Maven)
```

Las versiones de las imágenes salen de `versions.env` (ADR-0001). Los scripts de las suites lo cargan solos; para un
`docker compose` a mano, primero `. scripts/versions.sh` (bash) o `. scripts/versions.ps1` (PowerShell).
