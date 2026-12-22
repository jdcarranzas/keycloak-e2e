# E1.2 "Una versión nueva con un defecto" (Lab 3 §4.5): la imagen bajo prueba con UNA clase recompilada.
# La fuente mutada (Organizations.java) la deja aquí scripts/experimento.sh, copiada de las fuentes descargadas con
# un solo cambio (sed): `parts < MIN_DOMAIN_PARTS` -> `parts <= MIN_DOMAIN_PARTS`. Las fuentes no se tocan.
# BASE y KEYCLOAK_LEGACY_VERSION llegan de versions.env por --build-arg (KC-04).
ARG BASE
ARG KEYCLOAK_LEGACY_VERSION
FROM ${BASE} AS kc

FROM eclipse-temurin:21-jdk-alpine AS build
ARG KEYCLOAK_LEGACY_VERSION
COPY --from=kc /opt/keycloak/lib/lib/main /kc/main
COPY Organizations.java /src/org/keycloak/organization/utils/Organizations.java
# DL3003: `jar uf` stores paths relative to the working directory; the cd only lasts for this RUN.
# hadolint ignore=DL3003
RUN javac -nowarn -proc:none -cp "/kc/main/*" -d /out /src/org/keycloak/organization/utils/Organizations.java \
 && cd /out && jar uf /kc/main/org.keycloak.keycloak-services-${KEYCLOAK_LEGACY_VERSION}.jar org/keycloak/organization/utils/*.class

FROM ${BASE}
ARG KEYCLOAK_LEGACY_VERSION
COPY --from=build /kc/main/org.keycloak.keycloak-services-${KEYCLOAK_LEGACY_VERSION}.jar /opt/keycloak/lib/lib/main/
