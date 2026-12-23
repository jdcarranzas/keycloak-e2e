# Tanda 02 · Los cuatro niveles de prueba sobre la imagen que se despliega

**Estado:** cerrada (2026-12-22). La última fue KC-13a; la casilla abierta de KC-11 pasó a "Mejoras futuras" (tanda 03). Avance: [PROGRESO.md](PROGRESO.md). Decisiones R1–R9 abajo.

**Objetivo de la tanda:** al cerrarla, las suites de componente, integración, sistema y atributos de calidad corren contra la misma
imagen que publica el CI; cada diferencia con las cifras de las entregas está explicada; y lo que encontró cada proyecto por separado
quedó aplicado al otro.

**Referencia de las entregas (Keycloak `d22c7c58`; no son cifras de esta imagen):** D1 114/114, mutación 61/62 dentro del alcance ·
D2 71 veredictos, 59 PASS y 12 FAIL por 9 defectos · D3 57 casos, 56 PASS y 1 FAIL · D4 seis escenarios con táctica y regresión.

Orden: KC-08 → KC-09 → KC-10 → KC-11 → KC-12 → KC-13a. El camino corto sigue en la [tanda 03](tanda-03.md): KC-16 → KC-18. El resto de
KC-13 está ahí, en "Mejoras futuras".

### Lo que dejó la tanda 01 (aplica a toda la tanda)

- **Las suites siguen en el build histórico.** Leen `KEYCLOAK_LEGACY_IMAGE`, `_COMMIT` y `_VERSION` de `versions.env` (ADR-0001, transición).
  Pasar una suite a la imagen desplegada es poner `KC_IMAGE` y que su compose o `KeycloakImage.java` deje de caer en `LEGACY`;
  la tanda termina cuando ninguna suite lee esas claves y se borran de `versions.env`.
- **Imagen de `prod`.** `environments/prod.tfvars` apunta a `ghcr.io/jdcarranzas/keycloak-e2e:<SHA completo>`, publicada por el CI (KC-07).
  Falta aplicarla: el `prod` local sigue con la imagen del repo de origen hasta el próximo despliegue. El paquete es
  público desde el 2026-12-22: se descarga sin `docker login`.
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
- **R8 · Medición de KC-12 (registrada antes de medir).** Escenarios, entorno, umbrales, hipótesis y reglas, en
  [R8](#r8--medición-de-los-escenarios-de-calidad), abajo. No cambian después de ver resultados.
- **R9 · Corrección del despliegue (registrada antes de medir).** Hipótesis, prueba de las dos políticas y regla para elegir, en
  [R9](#r9--corrección-del-despliegue), dentro de KC-13a.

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
      **Pasa a "Mejoras futuras"** ([tanda 03](tanda-03.md)).

**Avance (2026-12-22):** PR #13. 15 defectos abiertos, 2 diferencias de versión y 5 comportamientos en verde a propósito. `just lint`
comprueba que `DEFECTOS.md`, `expected-failures.tsv` y el total del README coincidan. La búsqueda en Keycloak está hecha. La última casilla sigue abierta por `D4-H3`: es de
seguridad, ya era público en la evidencia de D3 y D4, y Juan decide cómo sigue.

**Fuera de alcance:** enviar parches a Keycloak. **Depende de:** KC-08, KC-09, KC-10.

---

## KC-12 · Escenarios de calidad sobre la topología real

**Como** operador, **quiero** QS-1 a QS-6 sobre el despliegue de Terraform, **para** saber qué cumple la plataforma y no solo la base
del curso.

**Criterios de aceptación**
- [x] Los seis escenarios conservan sus seis elementos y umbrales; cambia el entorno, y se dice.
- [x] QS-1, QS-2 y QS-2b en la máquina de referencia, 3 repeticiones y mediana. `prod` usa 2 réplicas de 2 vCPU: esa forma falló
      con 400 usuarios en D4 (p95 1 222 ms, una corrida). Hipótesis a comprobar, no resultado.
- [x] QS-3 contra la configuración por defecto y contra la táctica de bloqueo.
- [x] QS-4 usa `deploy.ps1` en vez del script de D4; umbral 0 logins fallidos en cada repetición. **Pasa a KC-13:** el
      intento del 2026-12-22 es INCONCLUSO, porque GHCR respondió `unauthorized` al descargar la imagen.
      Medido en KC-13a: 0 logins fallidos en 3 de 3.
- [x] Ninguna medición corre en paralelo con otra ni en runners de GitHub.

**Cierre (2026-12-22):** tabla en `verification/quality/evidence/KC-12-plataforma.md`. En `platform/`, QS-1, QS-2 y QS-3 con bloqueo pasan;
QS-2b y QS-3 por defecto fallan. Por decisión de Juan se cierra con lo medido: QS-4 y QS-5 en `platform/` y el atributo de QS-6 pasan a
KC-13.

### R8 · Medición de los escenarios de calidad

Registrada el 2026-12-22, **antes** de la primera corrida. Los umbrales son los de la entrega 4; cambia el entorno. Las cifras
comparan configuraciones en esta máquina (32 CPU, 43,6 GiB para Docker, Windows 11): no prometen capacidad.

**Entornos.** La imagen es la que nombra `prod.tfvars` (R1), y cada corrida guarda su digest.
- **Compose:** el de D4, como `keycloak-verify-d4`: una instancia de 2 vCPU y 2 GB, PostgreSQL con 2 vCPU. Solo cambia la imagen.
- **`platform/`:** Terraform, como `keycloak-verify-prod-*`: dos réplicas de 2 vCPU y 2 GB, PostgreSQL con 1 vCPU y HAProxy con
  0,5 vCPU, 32 conexiones por réplica, cola de 5 s y chequeo a `/health/live`. De compose a `platform/` todo esto cambia a la vez: ese
  paso mide la topología en bloque, no cada causa.

#### Escenarios de ejecución

| Elemento | QS-1 · Performance | QS-2 · Escalabilidad | QS-3 · Seguridad |
|---|---|---|---|
| **Fuente** | 20 miembros de organizaciones, concurrentes | 200 miembros concurrentes. **QS-2b:** 400 | Un atacante externo, sin autenticar, que conoce un usuario válido |
| **Estímulo** | 20 % login, 60 % renovación de *token*, 20 % `userinfo`; 1 s de pausa; 60 s | La misma mezcla, en un pico de 60 s | 100 intentos de login sobre una cuenta, uno cada 1,5 s; la contraseña correcta es la 50 |
| **Artefacto** | El sistema desplegado, por su balanceador (endpoints OIDC del realm `team-f`) | Igual que QS-1 | El endpoint de *token* del realm `team-f`, por el balanceador |
| **Entorno** | Compose y luego `platform/`; 1.000 usuarios y 100 organizaciones, datos nuevos y 30 s de calentamiento no medido | Igual que QS-1, en operación pico | Solo `platform/`; datos nuevos y contador de fallos en cero. Dos configuraciones: por defecto y con bloqueo temporal |
| **Respuesta** | Cada miembro recibe su respuesta correcta | Las peticiones del pico se procesan sin degradar el servicio | El sistema detecta la serie de fallos y deja de aceptar intentos, incluso con la contraseña correcta |
| **Medida de la respuesta** | **p95 < 250 ms** y **errores de servidor < 0,1 %**, mediana de 3 repeticiones. Fuente: SLO de ejemplo de Keycloak. [Suposición]: 60 s medidos en el cliente | Los mismos umbrales, fuente y suposición | **0 logins exitosos** del atacante en cada una de 3 repeticiones. Fuente: [Suposición] del equipo |

#### Escenarios de diseño

| Elemento | QS-4 · Deployabilidad | QS-5 · Integrabilidad | QS-6 · Modificabilidad |
|---|---|---|---|
| **Fuente** | Un operador | El equipo de una aplicación nueva | Un desarrollador que conoce el módulo Organizations |
| **Estímulo** | Desplegar un cambio que exige reiniciar Keycloak: `keycloak_log_level` de INFO a WARN. Las métricas de D4 ya vienen activas en la imagen | Integrar por OIDC `portal-b2b` (vía de la guía) y `facturacion` (*mapper* propio), con el contrato de D4 | Rechazar nombres de más de 255 caracteres (ensayo 1). **QS-6b:** agregar el campo `contactEmail`. Táctica: el dato como atributo |
| **Artefacto** | El despliegue: `platform/deploy/deploy.ps1` | Clientes, *scopes* y *mappers* del realm | El código de Keycloak 26.8.4 y sus pruebas |
| **Entorno** | Solo `platform/`, desplegado antes con el mismo `deploy.ps1`, Terraform y estado; un cliente inicia sesión cada 500 ms desde 10 s antes | Compose y luego `platform/`, recién desplegados, con `sq-login` ya integrado | Compose. No depende de la topología |
| **Respuesta** | El cambio queda activo en las dos réplicas y el servicio sigue respondiendo | La aplicación recibe sus datos y los clientes existentes siguen igual | Crear y editar con 256 dan 400 con mensaje; con 255 se aceptan |
| **Medida de la respuesta** | **0 logins fallidos** en cada una de 3 repeticiones, **1 comando** y **≤ 5 min**. Fuente del 0: guía de Keycloak; el resto, [Suposición] | **3 de 3 datos**, **0 archivos** modificados, **0 reinicios**, **≤ 3 objetos** y **0 cambios** en el *token* de `sq-login`. Fuente: [Suposición] | **≤ 2 archivos de producción en 1 módulo**, **0 pruebas existentes modificadas** y **4 de 4 casos**. Fuente: [Suposición] |

#### Hipótesis

- **QS-1 y QS-2:** PASS en compose y en `platform/`.
- **QS-2b:** FAIL por p95 en los dos. En `platform/`, sin 503: con 64 conexiones activas y ~350 peticiones/s, la cola estimada es de
  ~1 s, menos que los 5 s. HAProxy de D4 no tiene ese límite.
- **600 usuarios** (informativas, una corrida por entorno, sin veredicto): en compose se repite D4-H1, con el balanceador sacando a la
  única instancia y contestando 503. En `platform/`, p95 alto pero sin sacar réplicas: el chequeo usa otro puerto y tolera 3 fallos de 3 s.
- **QS-3:** por defecto, FAIL con un login en el intento 50; con bloqueo, PASS.
- **QS-4:** FAIL en al menos una repetición, con **causa abierta**. Candidatas: KC9-H1; HAProxy revisa `/health/live` y no
  `/health/ready`; falta `init-state down` al volver de MAINT; conexiones cortadas al apagar la réplica.
- **QS-5:** guía FAIL (cambia el *token* de `sq-login`); *mapper* propio PASS.
- **QS-6:** ensayo 1 PASS, QS-6b FAIL por archivos y módulos, atributo PASS. D4-H4 se repite.

#### Reglas

- Una medición a la vez y nunca en GitHub. Orden: compose (QS-1, QS-2, QS-2b, 600, QS-5, QS-6) y luego `platform/` (QS-1, QS-2, QS-2b,
  600, QS-3, QS-4, QS-5).
- Antes de cada bloque se guardan la carga y los contenedores activos. No se mide si, en promedio de 30 s, un contenedor ajeno pasa de
  1 CPU, todos pasan de 2 CPU o la máquina pasa de 25 %.
- **QS-3 en compose** solo se mide si el resultado en `platform/` no es el de la hipótesis. Si no se mide, la tabla dice "no medido".
- **QS-4 en compose** (dos réplicas con el script de D4 y el mismo cambio) solo se mide si falla en `platform/`, para separar la versión
  de la topología.
- **QS-4, control del plan:** antes del cambio, el plan solo puede reemplazar las dos réplicas de `keycloak-verify-prod`. Si toca la base,
  un volumen, una red o el balanceador, no se aplica.
- **QS-4, efecto y causa:** WARN se comprueba por su efecto (ningún registro INFO en la réplica nueva). Cada login fallido se atribuye con
  los registros con hora de HAProxy, de las réplicas y de `deploy.ps1`. Si no alcanzan, la causa es "no determinada".
- **QS-6b está adaptado.** El parche de D4 no aplica a 26.8.4: su archivo de cambios de esquema (`27.0.0`) no existe y cambió una línea
  vecina en `ModelToRepresentation`. El mismo `changeSet` pasa a `jpa-changelog-26.8.0.xml`; son las mismas líneas agregadas. **D4-H4**
  se prueba con esa imagen y sigue siendo de una compilación propia, no un defecto entre versiones publicadas.
- Sistema que no se despliega, datos que no son los esperados o respuestas incorrectas: INCONCLUSO, y se detiene. Un FAIL se reporta y
  no se corrige aquí.

**Depende de:** KC-11.

---

## KC-13a · Despliegue sin cortes

**Como** operador, **quiero** desplegar un cambio sin que falle ningún login, **para** no tener que elegir entre actualizar y atender.
Es la parte de KC-13 que la medición señaló primero; el resto pasó a "Mejoras futuras" (tanda 03).

**Criterios de aceptación**
- [x] **QS-4 en `platform/`** con `deploy.ps1`, antes y después de corregir el despliegue, con el escenario, el umbral y las reglas de R8. El
      intento del 2026-12-22 fue INCONCLUSO: GHCR respondió `unauthorized`.
- [x] ***Health check* de la réplica (`KC9-H1`):** acepta cualquier `"UP"` de `/health/ready` aunque el estado general sea DOWN. Se corrige y
      se prueba en el despliegue progresivo.
- [x] **Réplica recién creada:** D4 vio un login enviado a una instancia antes de su primer chequeo y lo corrigió con `init-state down`; el
      HAProxy de la plataforma no lo tiene. Se prueba con `docker kill` y reinicio.
- [x] **Liveness o readiness:** ADR con una sola política, probada con la BD caída y con una réplica arrancando.
- [x] **QS-5 en `platform/`:** vía de la guía y *mapper* propio, con las medidas de R8.
- [x] **QS-6, dato como atributo:** 256 caracteres dieron 500 en 26.8.4 y la entrega reportó 4 de 4. Se prueba igual en `d22c7c58` y en 26.8.4.
- [x] La fila D2-H1 de `DEFECTOS.md` dice lo medido en KC-12 al editar.
- [x] Regresión: `just verify-system` y una corrida de QS-1.

### R9 · Corrección del despliegue

Registrada el 2026-12-22, **antes** de la primera corrida. QS-4, QS-5 y QS-1 usan los escenarios, umbrales y reglas de R8. Las cifras comparan
configuraciones en esta máquina; no prometen capacidad.

#### Hipótesis

- **QS-4 antes:** FAIL en al menos una repetición. Es la hipótesis de R8, con las mismas causas candidatas.
- **QS-4 después:** 0 logins fallidos en 3 de 3 con las dos políticas. Al desplegar, la réplica sale por MAINT y no por su chequeo; lo que
  decide es que no vuelva antes de poder atender.
- **BD caída:** ningún login funciona con ninguna política. Con *liveness* siguen respondiendo *discovery* y JWKS, que salen de la caché; con
  *readiness* HAProxy saca las dos réplicas y todo da 503. Se espera menos fallos con *liveness*.
- **Réplica arrancando:** 0 fallos con *readiness*; con *liveness* puede haber alguno, si `/health/live` responde antes de que la réplica atienda.
- **QS-5:** guía FAIL y *mapper* propio PASS, como en compose.
- **Atributo de 256:** 500 en 26.8.4 y 400 en `d22c7c58`. La validación de longitud está en el código de `d22c7c58` y no en el de 26.8.4.

#### Prueba de las dos políticas

`quality/politica/correr.sh`, una corrida por política, con las correcciones ya puestas y lo único distinto es la ruta del chequeo de HAProxy.
Un cliente pide cada 500 ms un login, *discovery* y JWKS por el balanceador. Fallo: cualquier respuesta distinta de 200, o ninguna en 10 s.
- **BD caída:** se detiene PostgreSQL 60 s y se vuelve a iniciar. Se cuentan los fallos de las tres peticiones desde que se detiene hasta 60 s
  después de iniciarla.
- **Réplica arrancando:** `docker kill` de la réplica 2, 15 s, y se inicia. Se cuentan los fallos hasta 60 s después de iniciarla.

**Regla para elegir**, en este orden: 0 logins fallidos en QS-4; menos fallos con la BD caída; si empatan (la misma cuenta), *readiness*.

#### Reglas

- QS-4 antes y después: 3 repeticiones, con el mismo comando. **Después** se mide con las dos políticas. Máximo 3 intentos de arreglo; si el
  último falla, se reporta como FAIL.
- Se corrige solo lo que señale la evidencia, y KC9-H1 e `init-state down`, que ya la tienen (KC-09 y D4).
- Carga ajena: se espera 10 minutos y se reintenta hasta 3 veces; después, INCONCLUSO.
- Máximo 1 hora de medición, además de la regresión. Si no alcanza, se dice qué quedó sin medir.

**Depende de:** KC-12.
