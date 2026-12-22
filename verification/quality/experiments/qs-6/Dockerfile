# Imagen derivada de QS-6: la imagen bajo prueba + los archivos que cambia un parche, recompilados.
# El contexto lo arma construir.sh. Cada .java va al jar de su módulo; cada recurso, a su ruta dentro del jar.
# BASE y KEYCLOAK_LEGACY_VERSION llegan de versions.env por --build-arg (KC-04).
ARG BASE
ARG KEYCLOAK_LEGACY_VERSION
FROM ${BASE} AS kc

FROM eclipse-temurin:21-jdk-alpine AS build
ARG KEYCLOAK_LEGACY_VERSION
COPY --from=kc /opt/keycloak/lib/lib/main /kc/main
COPY --from=kc /opt/keycloak/lib/lib/boot /kc/boot
COPY fuentes/ /src/
COPY empaquetar.sh /
RUN KEYCLOAK_LEGACY_VERSION="${KEYCLOAK_LEGACY_VERSION}" sh /empaquetar.sh

FROM ${BASE}
COPY --from=build /kc/main/org.keycloak.keycloak-*.jar /opt/keycloak/lib/lib/main/
# Keycloak transforma las entidades JPA al construirse: si cambian, hay que repetir el build.
RUN /opt/keycloak/bin/kc.sh build --db=postgres --health-enabled=true
