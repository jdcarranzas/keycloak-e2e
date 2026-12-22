# Historias de usuario

Se trabajan por **tandas** de 3 a 8 historias. Al cerrar una tanda se revisa el resultado, se ajusta el `CLAUDE.md` con lo
aprendido y se corrige la siguiente.

| Tanda | Tema | Estado |
|---|---|---|
| [01](tanda-01.md) | Un repo, una versión y un CI (KC-01 a KC-07) | KC-01 a KC-06 hechas (PRs #1–#6 en `keycloak-e2e-archivo`, 2026-12-22; historial reescrito); KC-07 en piloto con la rama `cs-09-infra-workflow` de `ci-standard` |
| [02](tanda-02.md) | Los cuatro niveles de prueba sobre la imagen que se despliega (KC-08 a KC-13) | borrador, ajustado con lo aprendido en la 01 |
| [03](tanda-03.md) | El ciclo completo: desplegar, verificar, romper, recuperar y mostrar (KC-14 a KC-18) | borrador |

Formato de cada historia: **como / quiero / para**, criterios de aceptación verificables, fuera de alcance y dependencias.
Una historia = una rama `kc-NN-<tema>` = un PR.

**Prerrequisito en otro repo:** CS-09 (`infra.yml` en `ci-standard`). Su borrador está al final de la tanda 01; se trabaja en
una sesión abierta en `ci-standard/`, como pide el estándar.
