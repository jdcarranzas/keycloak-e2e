# Historias de usuario

Se trabajan por **tandas** de 3 a 8 historias. Al cerrar una tanda se revisa el resultado, se ajusta el `CLAUDE.md` con lo
aprendido y se corrige la siguiente.

| Tanda | Tema | Estado |
|---|---|---|
| [01](tanda-01.md) | Un repo, una versión y un CI (KC-01 a KC-07) | cerrada (2026-12-22): KC-01 a KC-06 en `keycloak-e2e-archivo` (PRs #1–#6; historial reescrito), KC-07 en los PRs #4 y #6 |
| [02](tanda-02.md) | Los cuatro niveles de prueba sobre la imagen que se despliega (KC-08 a KC-13a) | cerrada (2026-12-22); una casilla de KC-11 pasó a mejoras futuras |
| [03](tanda-03.md) | El ciclo completo: desplegar, verificar, romper, recuperar y mostrar (KC-16 y KC-18; KC-14, KC-15, KC-17 y el resto de KC-13, en mejoras futuras) | cerrada (2026-12-22) |

Para retomar el trabajo: [PROGRESO.md](PROGRESO.md).

Formato de cada historia: **como / quiero / para**, criterios de aceptación verificables, fuera de alcance y dependencias.
Una historia = una rama `kc-NN-<tema>` = un PR.

**Prerrequisito en otro repo:** CS-09 (`infra.yml`), publicado en `ci-standard` v1.2.0.
