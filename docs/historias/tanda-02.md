# Tanda 02 · Los cuatro niveles de prueba sobre la imagen que se despliega

**Estado:** en curso (2026-12-22). KC-08, KC-09 y KC-10 cerradas; KC-11 fusionada, con una casilla abierta. Decisiones R1–R7 abajo.

**Objetivo de la tanda:** al cerrarla, las suites de componente, integración, sistema y atributos de calidad corren contra la misma
imagen que publica el CI; cada diferencia con las cifras de las entregas está explicada; y lo que encontró cada proyecto por separado
quedó aplicado al otro.

**Referencia de las entregas (Keycloak `d22c7c58`; no son cifras de esta imagen):** D1 114/114, mutación 61/62 dentro del alcance ·
D2 71 veredictos, 59 PASS y 12 FAIL por 9 defectos · D3 57 casos, 56 PASS y 1 FAIL · D4 seis escenarios con táctica y regresión.

Orden: KC-08 → KC-09 → KC-10 → KC-11 → KC-12 → KC-13.

### Lo que dejó la tanda 01 (aplica a toda la tanda)

- **Las suites siguen en el build histórico.** Leen `KEYCLOAK_LEGACY_IMAGE`, `_COMMIT` y `_VERSION` de `versions.env` (ADR-0001, transición).
  Pasar una suite a la imagen desplegada es poner `KC_IMAGE` y que su compose o `KeycloakImage.java` deje de caer en `LEGACY`;
  la tanda termina cuando ninguna suite lee esas claves y se borran de `versions.env`.
- **Imagen de `prod`.** `environments/prod.tfvars` apunta a `ghcr.io/jdcarranzas/keycloak-e2e:<SHA completo>`, publicada por el CI (KC-07).
  Falta aplicarla: el `prod` local sigue con la imagen del repo de origen hasta el próximo despliegue. El paquete es privado: hace
  falta `docker login ghcr.io` para descargarla, también en KC-08 y KC-09.
- **Los jobs del CI no comparten disco.** `regression` no ve los reportes de `test`: una suite nueva deja sus cifras en su propio job, y
  lo que falta se omite de `metrics.extra.json`, no se escribe como 0.
- **Tiempo del CI:** unos 15 min por run, en serie. El *smoke* de KC-09 se suma a ese tiempo.
- **Versión de Keycloak: `26.8.4`** (ADR-0002, 2026-12-22). Reemplazó a `26.8.0` por la CVE crítica CVE-2026-114938; 0 críticas
  y `.trivyignore` eliminado. El `kc-schema` de D1 ya crea el esquema con 26.8.4.
- **Árbol de Keycloak por commit.** `scripts/fetch-keycloak.sh` trae `services` y `js` en modo disperso; `.` trae el árbol completo
  (D1 lo necesita para compilar). El `openapi.json` que regeneró el equipo no está en el parche: el lado consumidor regenera
  `keycloak-admin-client/src/generated` con Kiota desde el `openapi.json` del commit (ver `scripts/contract-consumer.sh`).
- **Ya existe la red rápida.** `just test` corre el contrato consumidor de D2 (16 PASS + H-8 esperado) y `just regression` el plan
  contra OPA. Las suites nuevas se suman con JUnit en `reports/` y pasan por `scripts/junit.py`.
- **Defectos conocidos.** `docs/DEFECTOS.md` + `verification/expected-failures.tsv` ya implementan el fallo esperado estricto (H-8).
  KC-11 lo extiende; no hace falta otro mecanismo.

### Decisiones de la revisión (2026-12-22)

- **R1 · Imagen bajo prueba.** `KEYCLOAK_IMAGE` de `versions.env` es la **base** oficial, no la que se despliega. Las suites prueban la que
  publica el CI: la que nombra `prod.tfvars`. Llega por `KC_IMAGE`, sin una segunda copia de la referencia, y cada corrida guarda el
  digest. En un PR, el *smoke* prueba la imagen construida en ese mismo run desde `platform/image`.
- **R2 · Ambiente aislado.** La verificación usa Terraform con `project_name=keycloak-verify`, y estado, `TF_DATA_DIR`, subredes y puertos
  propios. Nunca lee ni toca el estado, los contenedores o los volúmenes de `keycloak-dev` ni `keycloak-prod`. Antes de aplicar, el plan
  debe mostrar solo recursos `keycloak-verify-*` por crear; si no, se detiene.
- **R3 · Realm y correo de prueba.** El realm se carga por la Admin API después de desplegar (la plataforma no arranca con
  `--import-realm`). Mailpit y el runner se unen a la red backend de `keycloak-verify`. Los módulos de Terraform no cambian por esto.
- **R4 · Un factor a la vez.** Para explicar una diferencia: primero la imagen nueva en el compose original de la suite (cambia solo la
  versión) y después sobre `platform/` (cambia solo la topología).
- **R5 · Fallos esperados por suite.** Hoy `scripts/junit.py` exige que **todos** los listados aparezcan en el reporte: agregar T24 rompería
  `just test`. Cada línea lleva su suite, y los identificadores llevan la entrega (`D3-H1`), porque `H-1` se repite entre entregas.
- **R6 · CI.** La verificación va en `verify.yml`, aparte de `ci.yml`: *smoke* en cada PR; completa manual y programada. `infra.yml` y los
  10 gates no cambian. Sin runners propios.
- **R7 · Fallo nuevo.** Si un caso que pasaba falla, no se marca como esperado ni se cambia la aserción para ponerlo en verde: se
  diagnostica y se reporta. Solo Juan acepta un fallo esperado nuevo.

---

## KC-08 · Suite de sistema contra la plataforma

**Como** operador, **quiero** correr las pruebas funcionales por el balanceador de Terraform, **para** probar el sistema que opero y no
un montaje parecido.

**Criterios de aceptación**
- [x] `just verify-system` corre los 57 casos de D3 contra `platform/` (dos réplicas y HAProxy), con URL y credenciales por variable.
- [x] Despliega y destruye `keycloak-verify` (R2), falle o no; al final no queda nada suyo y lo demás sigue igual (lista de
      contenedores antes y después).
- [x] El realm de prueba y Mailpit se agregan solo para verificar (R3); el despliegue `prod` no los trae.
- [x] T24 queda como fallo esperado estricto de esta suite (R5), si sigue fallando en 26.8.4.
- [x] Tabla caso por caso: `d22c7c58`, imagen actual en el compose de D3, e imagen actual en `platform/` (R4). Todo cambio de veredicto
      tiene causa: versión, topología o prueba.
- [x] Las pruebas esperan con condición, no con pausas; tres corridas seguidas dan el mismo resultado.

**Cierre (2026-12-22):** PR #9. Tabla en `verification/system/evidence/KC-08-imagen-publicada.md`. T10 y T11 cambian por la versión
y Juan los aceptó como fallos esperados (`D3-V1`).

**Depende de:** KC-07.

---

## KC-09 · Suite de integración contra la imagen publicada

**Como** desarrollador, **quiero** las sub-estructuras de D2 sobre la imagen por digest, **para** no compilar Keycloak en cada corrida.

**Criterios de aceptación**
- [x] `just verify-integration` corre S1 a S4, el lado proveedor de S2 y los flujos con Testcontainers y la imagen publicada (R1).
      El lado consumidor de S2 ya corre en `just test` (KC-06).
- [x] El *smoke* de PR (`verify.yml`, R6) usa un subconjunto fijo con tiempo máximo acordado al medirlo; la suite completa es programada
      o manual. Un defecto inyectado (p. ej. `E1.2`) hace fallar el *smoke*.
- [x] Los 12 FAIL conocidos quedan como fallos esperados estrictos de su suite (R5); `Req00KeycloakImageTest` se adapta a la imagen
      publicada o se retira con su motivo.
- [x] El runner es multiplataforma (hoy es `run-tests.ps1`) y conserva los códigos 0, 1 y 2.
- [x] No quedan contenedores ni redes al terminar, falle o no.
- [x] Misma tabla de comparación que KC-08.

**Cierre (2026-12-22):** PR #10. Tabla en `verification/integration/evidence/KC-09-imagen-publicada.md`. A los 11 FAIL conocidos que siguen
(el 12.º, C-T, corre en `just test`) se suma A1, diferencia de versión aceptada por Juan (`D2-V1`). *Smoke*: 8 minutos como máximo.
La primera corrida completa de `verify.yml` en `main` ([51137054420](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51137054420))
falló por el entorno, no por Keycloak: sistema pedía el token antes de que Keycloak terminara de arrancar, e integración no resolvía
`host.docker.internal` en Linux. Corregido en el PR #11, sin tocar ninguna aserción; la siguiente pasa completa
([51143177587](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51143177587): sistema 54 PASS y 3 FAIL esperados, 172 s;
integración 42 PASS y 12 FAIL esperados, 642 s).

**Depende de:** KC-08.

---

## KC-10 · Suite de componente con el código por commit

**Como** revisor, **quiero** reproducir las pruebas unitarias y de mutación, **para** ver el nivel de componente sin guardar Keycloak
en el repo.

**Criterios de aceptación**
- [x] `just verify-component` descarga el código del tag `26.8.4` con `fetch-keycloak.sh <commit>`, aplica el parche y corre los
      tiers de datos, lógica, API y UI. Solo compila `services`; los demás módulos son los artefactos oficiales `26.8.4` de Maven
      Central, con versión exacta, sin SNAPSHOT ni rangos y con checksum verificado (criterio cambiado por Juan el 2026-12-22,
      ADR-0003; antes pedía el árbol completo).
- [x] Si el parche no aplica en `26.8.4`, se documenta cada ajuste. Si el costo no se justifica, D1 se queda en `d22c7c58` y se
      rotula así (decisión en ADR).
- [x] Workflow aparte, manual y programado, con caché de Maven y pnpm. No bloquea PRs: la primera compilación tomó 12 min 42 s en
      una máquina de 32 CPU.
- [x] JaCoCo y PIT se publican como artefactos, con el alcance dicho junto a la cifra.

**Cierre (2026-12-22):** PR #12. Tabla en `verification/component/evidence/KC-10-fuentes-26.8.4.md`: 114 de 114 casos comparables con la
entrega, más `EX-5.7`, propio de 26.8.4. Mutación en los métodos bajo contrato: 61 de 63 con los tests originales y 62 de 63 con
`EX-5.7`. Este nivel prueba el código fuente del tag 26.8.4, no la imagen publicada.

**Depende de:** KC-09.

---

## KC-11 · Registro único de defectos conocidos

**Como** lector, **quiero** ver qué defectos encontró la verificación y si siguen vivos, **para** no confundir un CI verde con un
sistema sin defectos.

**Criterios de aceptación**
- [x] `docs/DEFECTOS.md` (hoy solo H-8): identificador único para los de D2, D3 y D4. Se unen los repetidos (`D2:H-1` y `D3:H-2`
      son el mismo).
- [x] Cada uno con reproducción, nivel que lo detecta, severidad, versión donde se vio y estado en `26.8.4`.
- [x] Los tests que los destapan se marcan como fallo esperado **estricto** en `verification/expected-failures.tsv`: si uno pasa,
      el CI falla (mecanismo de KC-06).
- [ ] Se busca si ya están reportados en Keycloak. Los de seguridad siguen su política de divulgación y no se publican antes.

**Avance (2026-12-22):** PR #13. 15 defectos abiertos, 2 diferencias de versión y 5 comportamientos en verde a propósito. `just lint`
comprueba que `DEFECTOS.md`, `expected-failures.tsv` y el total del README coincidan. La búsqueda en Keycloak está hecha. La última casilla sigue abierta por `D4-H3`: es de
seguridad, ya era público en la evidencia de D3 y D4, y Juan decide cómo sigue.

**Fuera de alcance:** enviar parches a Keycloak. **Depende de:** KC-08, KC-09, KC-10.

---

## KC-12 · Escenarios de calidad sobre la topología real

**Como** operador, **quiero** QS-1 a QS-6 sobre el despliegue de Terraform, **para** saber qué cumple la plataforma y no solo la base
del curso.

**Criterios de aceptación**
- [ ] Los seis escenarios conservan sus seis elementos y umbrales; cambia el entorno, y se dice.
- [ ] QS-1, QS-2 y QS-2b en la máquina de referencia, 3 repeticiones y mediana. `prod` usa 2 réplicas de 2 vCPU: esa forma falló
      con 400 usuarios en D4 (p95 1 222 ms, una corrida). Hipótesis a comprobar, no resultado.
- [ ] QS-3 contra la configuración por defecto y contra la táctica de bloqueo.
- [ ] QS-4 usa `deploy.ps1` en vez del script de D4; umbral 0 logins fallidos en cada repetición.
- [ ] Ninguna medición corre en paralelo con otra ni en runners de GitHub.

**Depende de:** KC-11.

---

## KC-13 · Lo que un proyecto le enseña al otro

**Como** operador, **quiero** aplicar a la plataforma los hallazgos de la verificación, **para** que consolidar mejore el sistema.

**Criterios de aceptación**
- [ ] **Réplica recién creada:** D4 vio un login enviado a una instancia antes de su primer chequeo y lo corrigió con
      `init-state down`. El HAProxy de la plataforma no lo tiene. Se reproduce con `docker kill` y reinicio, y se corrige si falla.
- [ ] **Liveness o readiness:** la plataforma usa `/health/live` (si cae la BD, readiness saca las dos réplicas); D4 usa
      `/health/ready` y el realm. ADR con una sola política, probada con BD caída y con réplica arrancando.
- [ ] ***Health check* de la réplica (`KC9-H1`):** el *health check* de la plataforma acepta cualquier `"UP"` de `/health/ready` aunque el
      estado general sea DOWN. Se reproduce, se corrige y se prueba en el despliegue progresivo.
- [ ] **Fuerza bruta:** la protección queda activa en los realms que crea la plataforma, con su costo escrito (el dueño puede quedar
      fuera 61 s).
- [ ] **Un solo SLO:** la plataforma mide 95 % ≤ 250 ms y 99.5 % sin 5xx en el servidor; D4, p95 < 250 ms y errores < 0.1 % en el
      cliente. Un documento define ambos y cuándo se usa cada uno.
- [ ] **Ventanas del burn rate lento:** con degradación constante la ventana 1x se dispara siempre que la 3x, así que romper solo el
      umbral 3x no se nota en las pruebas (KC-06). Agregar un perfil que cambie en el tiempo para cubrir cada ventana por separado.
- [ ] Cada corrección trae la misma prueba antes y después, y la regresión de los demás escenarios.

**Depende de:** KC-12.
