# Keycloak E2E

Plataforma de identidad con Keycloak, de punta a punta: **una sola imagen** se construye, se verifica en cuatro niveles
(componente, integración, sistema y atributos de calidad), se despliega con Terraform y se opera con SLOs y GameDay.

**Estado:** tanda 01 cerrada; sigue la 02. Las decisiones D1–D6 están en `docs/historias/tanda-01.md`.

## De dónde sale

| Origen (solo lectura) | Qué aporta | Destino |
|---|---|---|
| `devops-grupo-3/` | Imagen, Terraform, HAProxy, observabilidad, despliegue y GameDay | `platform/` |
| `team-f-sq-2026/` | Suites de las entregas 1 a 4 y su evidencia | `verification/` |

- **Los dos orígenes no se editan, mueven ni borran.** Tienen su propio `.git`; este repo los ignora en `.gitignore`.
- Lo que se importa sale de `git archive` de un commit anotado en `docs/PROCEDENCIA.md`, no de copiar la carpeta: así no
  entran `.env`, `.terraform/`, `target/` ni otros archivos ignorados.

## Estructura objetivo

```
platform/       image/ · terraform/ · observability/ · deploy/ · gameday/
verification/   component/ (D1) · integration/ (D2) · system/ (D3) · quality/ (D4)
evidence/       resúmenes y cifras citadas; las corridas completas van a un release
docs/           adr/ · historias/ · PROCEDENCIA.md · DEFECTOS.md
versions.env    única fuente de versiones y digests
justfile        check · regression · verify-* · up · down
```

## Reglas

- **Perfil: service.** Estándar en `../CLAUDE.md` → `ci-standard/STANDARD.md`; workflow `infra.yml`.
- **Se prueba lo mismo que se despliega:** toda suite recibe la imagen por digest desde `versions.env`. Ninguna versión de
  Keycloak se escribe a mano en otro archivo.
- **El código de Keycloak no se versiona aquí.** Se descarga por commit cuando una suite lo necesita; lo propio va como parche.
- **Una cifra dice sobre qué se midió:** versión, topología y máquina. Las de las entregas (`d22c7c58`) no se presentan como
  cifras de la imagen desplegada.
- **Un FAIL conocido se registra, no se esconde:** está en `docs/DEFECTOS.md` y se marca como fallo esperado estricto.
  Si empieza a pasar, el CI falla y se revisa.
- **PASS / FAIL / INCONCLUSO:** sistema no disponible o entorno mal reproducido es INCONCLUSO, nunca FAIL.
- Los umbrales se fijan antes de correr y no se mueven después.
- Rendimiento y GameDay no bloquean PRs: dependen del hardware.
- **Sin nombres, correos ni cuentas de terceros** en archivos, commits ni PRs. El README explica el origen en equipo y el rol de
  Juan sin nombrar a nadie (D5).
- Una historia = una rama `kc-NN-<tema>` = un PR.
- Lectura permitida fuera del repo: `../ci-standard/` y `../project-template/`. Nunca abrir los `.env` de los orígenes.
- README, mensajes de commit y código nuevo en inglés; historias, ADRs y documentación interna en español. Los identificadores en
  español que vienen de los orígenes no se renombran en la importación.
