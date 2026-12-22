# 0001 · Keycloak 26.8.0 en todo el repo y `versions.env` como única fuente

**Estado:** aceptada (2026-12-21, KC-04); **el punto 1 (versión 26.8.0) lo reemplaza [ADR-0002](0002-keycloak-26-8-4.md)**
(26.8.4, 2026-12-22). **Decide:** D3 de la tanda 01.

## Contexto

Los dos orígenes probaban imágenes distintas. La plataforma despliega la oficial `quay.io/keycloak/keycloak:26.8.0`; las
suites de las entregas corrieron sobre `team-f/keycloak:999.0.0-SNAPSHOT-d22c7c58`, compilada desde `main@d22c7c58` y que no
está en ningún registro. Además, cada versión (Keycloak, PostgreSQL, HAProxy, Mailpit, Toxiproxy, k6, ZAP, Trivy y la pila de
observabilidad) estaba escrita a mano en compose, Terraform, Dockerfiles, `pom.xml`, Java y scripts.

## Decisión

1. **Keycloak `26.8.0` oficial es la versión del repo**, fijada por tag y digest
   (`sha256:27b3230fbabb8c9ff3c66c864cf09dcd8a41aca82e5100679d109ef0eeb05741`, el registrado en la entrega 1 y verificado el
   2026-12-21 contra la imagen local).
2. **`versions.env` en la raíz es la única fuente** de versiones y digests. Lo leen:
   - el `Dockerfile` (`ARG KEYCLOAK_IMAGE`, sin valor por defecto: sin el argumento el build falla);
   - los compose, por interpolación con `${VAR:?…}`: la plataforma con `--env-file ../versions.env --env-file .env`, la
     verificación con `scripts/versions.sh` / `scripts/versions.ps1`, que cargan el archivo en el entorno;
   - Terraform, que lo parsea en `locals.versions` (las variables de imagen quedan como reemplazo opcional);
   - `KeycloakImage.java` y `pom.xml`, por variables de entorno del contenedor `it`;
   - los scripts de las suites.
3. `scripts/check-versions.sh` falla si aparece una versión de Keycloak o de una imagen de la pila escrita a mano fuera de
   `versions.env`. Las excepciones van en `scripts/check-versions.allow`, una por línea y con motivo.
4. **Las cifras medidas en `d22c7c58` son históricas.** Se citan con su versión y no se presentan como cifras de la imagen
   desplegada.

## Transición

Las suites siguen apuntando a la compilación histórica (`KEYCLOAK_LEGACY_*` en `versions.env`) hasta que la tanda 02
(KC-08 a KC-10) las mueva a `KEYCLOAK_IMAGE`. Cambiar ahora la imagen bajo prueba cambiaría lo que mide cada suite sin
correrlas, y correrlas es justamente el alcance de la tanda 02. Mientras tanto:

- `KC_IMAGE` sigue funcionando como reemplazo puntual de la imagen bajo prueba (sistema, calidad e integración).
- Dos líneas de `Req00KeycloakImageTest` mantienen `999.0.0-SNAPSHOT` y `d22c7c58`: una es una aserción y no se cambian
  aserciones en esta tanda. Están en `scripts/check-versions.allow`.

## Alternativas

- **Generar los compose y el Terraform desde una plantilla.** Descartada: agrega un paso de generación y archivos derivados
  que se desincronizan.
- **Valores por defecto en cada archivo** (`${POSTGRES_IMAGE:-postgres:17-alpine}`). Descartada: vuelve a escribir la versión
  a mano en cada sitio.
- **Fijar por digest todas las imágenes de la plataforma.** Pospuesta: para Terraform, otra cadena de imagen reemplaza los
  contenedores en el siguiente `apply`. Las imágenes de la plataforma conservan su tag; solo la base del `Dockerfile` va por
  digest, como pide KC-04.

## Consecuencias

- `docker compose` a mano necesita las versiones: la plataforma con `--env-file ../versions.env --env-file .env`, y la
  verificación con `. scripts/versions.sh` antes. Sin ellas, compose falla con un mensaje que dice qué falta.
- Subir Keycloak es cambiar una línea de `versions.env`. Pasar a `26.8.4` quitaría las dos CVE críticas que Trivy reporta hoy
  en `26.8.0` (ver `.trivyignore`), pero cambia D3 y queda a decisión de Juan.
- Las versiones de las imágenes de construcción de las suites (Maven, Node, Python, Temurin, UBI) no están en el alcance de
  KC-04 y siguen en sus Dockerfiles.
