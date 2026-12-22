# Tanda 02 · Los cuatro niveles de prueba sobre la imagen que se despliega

**Estado:** borrador, ajustado al cerrar la tanda 01 (2026-12-22). KC-07 ya publica la imagen que usa `prod`.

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
- **`runbook_url`** de las alertas apunta a `devops-grupo-3`. Moverlo a este repo cambia las anotaciones que compara promtool: se
  hace en un PR propio con las pruebas actualizadas a la vez.

---

## KC-08 · Suite de sistema contra la plataforma

**Como** operador, **quiero** correr las pruebas funcionales por el balanceador de Terraform, **para** probar el sistema que opero y no
un montaje parecido.

**Criterios de aceptación**
- [ ] `just verify-system` corre los 57 casos de D3 contra `platform/` (dos réplicas y HAProxy), con URL y credenciales por variable.
- [ ] El realm de prueba y Mailpit se agregan como *overlay* de verificación; el despliegue `prod` no los trae.
- [ ] Tabla caso por caso: `d22c7c58` frente a la imagen actual. Todo cambio de veredicto tiene causa: versión, topología o prueba.
- [ ] Las pruebas esperan con condición, no con pausas; tres corridas seguidas dan el mismo resultado.

**Depende de:** KC-07.

---

## KC-09 · Suite de integración contra la imagen publicada

**Como** desarrollador, **quiero** las sub-estructuras de D2 sobre la imagen por digest, **para** no compilar Keycloak en cada corrida.

**Criterios de aceptación**
- [ ] `just verify-integration` corre S1 a S4, el lado proveedor de S2 y los flujos con Testcontainers y la imagen de `versions.env`.
      El lado consumidor de S2 ya corre en `just test` (KC-06).
- [ ] El *smoke* de PR usa un subconjunto fijo con tiempo máximo acordado al medirlo; la suite completa es programada o manual.
- [ ] El runner es multiplataforma (hoy es `run-tests.ps1`) y conserva los códigos 0, 1 y 2.
- [ ] No quedan contenedores ni redes al terminar, falle o no.
- [ ] Misma tabla de comparación que KC-08.

**Depende de:** KC-08.

---

## KC-10 · Suite de componente con el código por commit

**Como** revisor, **quiero** reproducir las pruebas unitarias y de mutación, **para** ver el nivel de componente sin guardar Keycloak
en el repo.

**Criterios de aceptación**
- [ ] `just verify-component` descarga el código del tag `26.8.4` con
      `fetch-keycloak.sh <commit> .`, aplica el parche y corre los tiers de datos, lógica, API y UI.
- [ ] Si el parche no aplica en `26.8.4`, se documenta cada ajuste. Si el costo no se justifica, D1 se queda en `d22c7c58` y se
      rotula así (decisión en ADR).
- [ ] Workflow aparte, manual y programado, con caché de Maven y pnpm. No bloquea PRs: la primera compilación tomó 12 min 42 s en
      una máquina de 32 CPU.
- [ ] JaCoCo y PIT se publican como artefactos, con el alcance dicho junto a la cifra.

**Depende de:** KC-09.

---

## KC-11 · Registro único de defectos conocidos

**Como** lector, **quiero** ver qué defectos encontró la verificación y si siguen vivos, **para** no confundir un CI verde con un
sistema sin defectos.

**Criterios de aceptación**
- [ ] `docs/DEFECTOS.md` (hoy solo H-8): identificador único para los de D2, D3 y D4. Se unen los repetidos (`D2:H-1` y `D3:H-2`
      son el mismo).
- [ ] Cada uno con reproducción, nivel que lo detecta, severidad, versión donde se vio y estado en `26.8.4`.
- [ ] Los tests que los destapan se marcan como fallo esperado **estricto** en `verification/expected-failures.tsv`: si uno pasa,
      el CI falla (mecanismo de KC-06).
- [ ] Se busca si ya están reportados en Keycloak. Los de seguridad siguen su política de divulgación y no se publican antes.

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
- [ ] **Fuerza bruta:** la protección queda activa en los realms que crea la plataforma, con su costo escrito (el dueño puede quedar
      fuera 61 s).
- [ ] **Un solo SLO:** la plataforma mide 95 % ≤ 250 ms y 99.5 % sin 5xx en el servidor; D4, p95 < 250 ms y errores < 0.1 % en el
      cliente. Un documento define ambos y cuándo se usa cada uno.
- [ ] **Ventanas del burn rate lento:** con degradación constante la ventana 1x se dispara siempre que la 3x, así que romper solo el
      umbral 3x no se nota en las pruebas (KC-06). Agregar un perfil que cambie en el tiempo para cubrir cada ventana por separado.
- [ ] Cada corrección trae la misma prueba antes y después, y la regresión de los demás escenarios.

**Depende de:** KC-12.
