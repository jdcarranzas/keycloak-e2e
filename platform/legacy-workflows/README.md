# Workflows del origen (inactivos)

Copia de `.github/workflows/` de `devops-grupo-3` (ver `docs/PROCEDENCIA.md`). Están aquí, y no en `.github/workflows/`, para
que GitHub no los ejecute: `deploy.yml` necesita un runner autoalojado que este repo no registra (D4) y los otros tres usan las
rutas del repo original. KC-07 los reemplaza por el `ci.yml` de `ci-standard` y borra esta carpeta.
