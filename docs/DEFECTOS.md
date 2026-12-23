# Defectos conocidos

Lo que encontraron los cuatro niveles de prueba, en un solo registro. Un CI en verde significa que no
apareció ningún fallo fuera de los registrados, no que no existan otros defectos.

**Abiertos: 14** · 10 de Keycloak y 4 de otro origen: la documentación de Keycloak, un montaje de prueba y una compilación
propia. Las diferencias de versión y los comportamientos que las pruebas dejan en verde van aparte y no se cuentan.

## Cómo se lee

- **Id:** entrega y hallazgo (`D2-H1`), porque la numeración se repite entre entregas. `KC9-H1` salió al cerrar KC-09.
- **Fallo esperado:** su caso está en `verification/expected-failures.tsv` y el comando de su suite exige que siga fallando. Si empieza a
  pasar, el comando falla y se revisa este registro. `just lint` comprueba que los dos archivos coincidan, y también el total de
  abiertos de las tablas, de este encabezado y del README.
- **Severidad:** es una **escala propia**, no la de Keycloak ni CVSS.
  - **alta:** datos inconsistentes o servicio sin responder;
  - **media:** resultado incorrecto, o error 500 ante una entrada previsible;
  - **baja:** mensaje o documentación.
- **Visto en:** `d22c7c58` es la compilación de las entregas (`999.0.0-SNAPSHOT`); 26.8.4 es la imagen que se despliega. "No verificado en
  26.8.4" quiere decir que nadie lo midió ahí, no que esté corregido.
- **En el GitHub de Keycloak:** búsqueda del 2026-12-22 en los issues abiertos y cerrados. "Se parece" quiere decir que se leyó y **no** es
  el mismo caso. "No encontrado" vale para esa fecha y esos términos.

## 1. Defectos de Keycloak

| Id | Qué falla | Cómo se reproduce | Nivel | Severidad | Visto en | Estado en 26.8.4 | En el GitHub de Keycloak |
|---|---|---|---|---|---|---|---|
| D2-H1 (= D3:H-2) | Un texto más largo que la columna (nombre o alias de 256, descripción de 4001, URL de 2049) da 500 genérico en vez de 400. El límite solo está en la BD | `just verify-integration s1`: D4, D7, D8 y D9. En sistema, la sonda X05 de `verification/system/scripts/exploratoria.py` | Integración; sistema (exploratoria) | media | `d22c7c58` ([D2](../verification/integration/evidence/team-F-p2-es.md), [D3](../verification/system/evidence/team-F-p3-es.md)) | Sigue al crear ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado. Al editar también: 500 ([KC-12](../verification/quality/evidence/KC-12-plataforma.md)). Lo mismo con el valor de un atributo de 256, solo en 26.8.4: `d22c7c58` responde 400 ([KC-13a](../verification/quality/evidence/KC-13a-despliegue.md)). **Diferencia de versión aceptada por Juan (2026-12-22)**; no es un fallo esperado | Se parece: [#34981](https://github.com/keycloak/keycloak/issues/34981), un atributo de más de 255 en una organización; cerrado sin corregir |
| D2-H2 | Con 10 altas simultáneas del mismo nombre queda 1 fila, pero varias respuestas son 500 en vez de 409 | `just verify-integration s1`: D12 | Integración | media | `d22c7c58` ([D2](../verification/integration/evidence/s1-REQ-06.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | Se parece: [#39179](https://github.com/keycloak/keycloak/issues/39179), la misma restricción al renombrar, sin concurrencia; cerrado |
| D2-H3 | Si la BD no responde, la petición tampoco: sigue sin respuesta a los 35 s (se esperaba un error en ≤ 30 s) | `just verify-integration s1`: D13 | Integración | alta | `d22c7c58` ([D2](../verification/integration/evidence/s1-REQ-06.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | No encontrado (2026-12-22) |
| D2-H4 | Con una `redirectUrl` de 2048, la invitación da 500 y no se guarda, pero el correo ya salió con un enlace que no sirve | `just verify-integration s3`: M8 | Integración | alta | `d22c7c58` ([D2](../verification/integration/evidence/s3-REQ-07.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | Se parece: [#56364](https://github.com/keycloak/keycloak/issues/56364), también sale el correo de una invitación que no se guarda, pero al reinvitar tras vencer; abierto |
| D2-H5 | La `redirectUrl` admite 2048 en la organización y 255 como *redirect URI* de `account`, donde la documentación pide registrarla: da 500 | `just verify-integration s3`: M8 lo intenta y anota la respuesta en `s3-observado.txt`; no lo comprueba con una aserción | Integración | media | `d22c7c58` ([D2](../verification/integration/evidence/s3-REQ-07.md)) | Sigue: 500 en la corrida del 2026-12-22 sobre la imagen publicada (`20261222-130800`, no versionada). Sin caso propio | No encontrado (2026-12-22) |
| D2-H6 | Con un dominio vinculado al IdP, un usuario de otro dominio no puede entrar; la documentación dice que entra sin membresía | `just verify-integration s4`: I3 | Integración | media | `d22c7c58` ([D2](../verification/integration/evidence/s4-REQ-08.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | No encontrado (2026-12-22) |
| D2-H7 | Un invitado de otro dominio también es rechazado al entrar por el IdP; la documentación dice que la invitación prevalece | `just verify-integration s4`: I7 | Integración | media | `d22c7c58` ([D2](../verification/integration/evidence/s4-REQ-08.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | Se parece: [#52181](https://github.com/keycloak/keycloak/issues/52181), la invitación se pierde con un IdP del realm, sin rechazo por dominio; cerrado como corregido |
| D2-H8 | El cliente JS, creado como en la Admin UI, no tiene *timeout*: si Keycloak no responde, no avisa en ≤ 10 s. Con `timeout: 5000` sí (C-T.fix) | `just test`: C-T | Integración (contrato, consumidor) | media | `d22c7c58` ([D2](../verification/integration/evidence/s2-REQ-09.md)) | No verificado en 26.8.4: `just test` usa el cliente de `d22c7c58`, donde es fallo esperado | Se parece: [#42644](https://github.com/keycloak/keycloak/issues/42644), no se podía configurar un *timeout* por petición; cerrado |
| D3-H1 | Se acepta (201) un dominio exacto de 11 partes; el límite documentado es 10 y solo se aplica con comodín | `just verify-system`: T24 | Sistema | media | `d22c7c58` ([D3](../verification/system/evidence/team-F-p3-es.md)) | Sigue ([KC-08](../verification/system/evidence/KC-08-imagen-publicada.md)); fallo esperado | No encontrado (2026-12-22) |
| D4-H3 (= D3:X18) | Enumeración de cuentas: afecta a cualquier cuenta deshabilitada en el login por pasos | Ver la evidencia de [D4](../verification/quality/evidence/qs-3.md) | Calidad (seguridad) | media | `d22c7c58` ([D4](../verification/quality/evidence/team-F-p4-es.md)) | Confirmado por el dueño del repo; la evidencia versionada es de `d22c7c58` | Se parece: [#52676](https://github.com/keycloak/keycloak/issues/52676) (CVE-2026-4633), enumeración en el mismo paso, por otra causa; cerrado |

## 2. Diferencias de versión

Cambios de comportamiento entre las dos versiones, no regresiones de la plataforma. El dueño del repo los aceptó el 2026-12-22 y no se cuentan
como abiertos.

| Id | Qué cambia | Cómo se reproduce | Nivel | Severidad | Visto en | Estado en 26.8.4 |
|---|---|---|---|---|---|---|
| D3-V1 | Un alias con `*` o con `/` se rechaza con 400 (`ReservedCharValidator`); `d22c7c58` lo acepta (`OrganizationsValidation`) | `just verify-system`: T10 y T11 | Sistema | baja | 26.8.4 | Presente ([KC-08](../verification/system/evidence/KC-08-imagen-publicada.md)); fallo esperado hasta una versión que los acepte |
| D2-V1 | Al rechazar el alias `*`, el cuerpo es `{"error": …}`; `d22c7c58` responde `{"errorMessage": …}`, como pide el contrato. Mismo origen que D3-V1 | `just verify-integration s2`: A1 | Integración | baja | 26.8.4 | Presente ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado. El contrato no cambia |

## 3. Problemas de otro origen

De la documentación de Keycloak, del montaje de prueba de D4 y de una compilación propia. La columna "De quién" lo dice.

| Id | De quién | Qué falla | Cómo se reproduce | Nivel | Severidad | Visto en | Estado en 26.8.4 | En el GitHub de Keycloak |
|---|---|---|---|---|---|---|---|---|
| D2-H9 | Documentación | Quien se registra por invitación queda `MANAGED`; la documentación describe `UNMANAGED`. En el código parece intencional. Importa porque borrar la organización borra esas cuentas | `just verify-integration flujos`: B1 y B4 | Integración (flujos) | media | `d22c7c58` ([D2](../verification/integration/evidence/flujos-REQ-10.md)) | Sigue ([KC-09](../verification/integration/evidence/KC-09-imagen-publicada.md)); fallo esperado | Se parece: [#46914](https://github.com/keycloak/keycloak/issues/46914) pide poder elegir `UNMANAGED`; no trata la documentación; abierto |
| D4-H1 | Montaje de D4 | Con una sola instancia saturada, HAProxy la saca por no responder el chequeo en 1 s y contesta 503 a todo | En `verification/quality`: `POBLACIONES="600" bash quality/qs-1/knee-point.sh ref-base` | Calidad (escalabilidad) | alta | `d22c7c58` ([D4](../verification/quality/evidence/qs-2.md)) | Sigue en el compose de D4, con 400 y con 600 usuarios ([KC-12](../verification/quality/evidence/KC-12-plataforma.md)). En `platform/`, con las mismas cargas, no hubo 503 | No aplica |
| D4-H2 | Documentación | Editar el *mapper* de organización como dice la guía cambia el *claim* `organization` de todos los clientes | En `verification/quality`: `python quality/qs-5/integrar.py portal-b2b guia <carpeta>` | Calidad (integrabilidad) | media | `d22c7c58` ([D4](../verification/quality/evidence/qs-5.md)) | Sigue en el compose de D4 ([KC-12](../verification/quality/evidence/KC-12-plataforma.md)); en `platform/` también ([KC-13a](../verification/quality/evidence/KC-13a-despliegue.md)) | No encontrado (2026-12-22) |
| D4-H4 | Compilación propia | Una imagen propia con una columna nueva y el mismo número de versión no migra una BD existente: arranca sana y responde 500. No demuestra un defecto entre versiones publicadas | QS-6b: ensayo 2 sobre la BD del ensayo 1 ([pasos](../verification/quality/evidence/qs-6.md)) | Calidad (modificabilidad) | alta | `d22c7c58` ([D4](../verification/quality/evidence/qs-6.md)) | Se repite con una compilación propia de 26.8.4 ([KC-12](../verification/quality/evidence/KC-12-plataforma.md)) | No encontrado (2026-12-22) |

## 4. Verdes a propósito

Estas pruebas de componente **pasan porque afirman el comportamiento actual**, que es un hallazgo. Las cuatro primeras están marcadas
`[caracterización]` o `Caracterización [Hallazgo]`; ST-6.3 no lleva la marca. Si Keycloak cambia lo que
afirman, se ponen en rojo y se revisa esta tabla. Se reproducen con `just verify-component` y el tier indicado.
Los cinco pasan igual en el código fuente de 26.8.4 ([KC-10](../verification/component/evidence/KC-10-fuentes-26.8.4.md)); el detalle está en
[D1, §9](../verification/component/evidence/team-F-p1-es.md).

| Id | Caso (tier) | Qué afirma la prueba | Por qué es un hallazgo |
|---|---|---|---|
| D1-HA1 | EX-4.3 (`api`) | `update(null)` lanza `NullPointerException` | `create(null)` sí responde 400 |
| D1-HL1 | DT-3.16 (`logica`) | A un miembro gestionado se le rechaza un email de un dominio de la organización sin IdP | La documentación dice que ese dominio también participa en la validación |
| D1-HD1 | EX-1.8 (`datos`) | `ORG` acepta un realm y un grupo que no existen | No hay clave foránea: la integridad depende solo de la capa JPA |
| D1-HD2 | EX-2.10 (`datos`) | `ORG_DOMAIN` acepta un realm distinto del de su organización | La unicidad del dominio depende de esa columna |
| D1-HU2 | ST-6.3 (`ui`) | Deshabilitar la organización desde la cabecera la guarda con `enabled=false` | La cabecera guarda `form.getValues()` sin pasar por la validación del formulario (`handleSubmit`), con las ediciones pendientes de *Settings*. Esto sale de leer el código (`DetailOrganization.tsx`, línea 108, igual en 26.8.4); la prueba no lo afirma |

## 5. Corregidos

| Id | De quién | Qué fallaba | Corrección | Comprobación |
|---|---|---|---|---|
| KC9-H1 | Plataforma | El *health check* aceptaba cualquier `"UP"` de `/health/ready`, aunque el estado general fuera DOWN: una réplica se daba por sana sin poder atender. `verify.yml` recibió 503 de un despliegue ya dado por sano ([51137054420](https://github.com/jdcarranzas/keycloak-e2e/actions/runs/51137054420)) | KC-13a: exige el código 200 (`platform/terraform/modules/keycloak/main.tf`) | Con la BD detenida, en la misma réplica: el chequeo viejo la da por sana y el nuevo no ([KC-13a](../verification/quality/evidence/KC-13a-despliegue.md)). Llega a `prod` con el próximo despliegue |
