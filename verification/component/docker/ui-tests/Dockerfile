# ui-tests: Node 24.22.2 (= node.version de keycloak/js/pom.xml) + librerías nativas que necesita
# Kiota (generador .NET de keycloak-admin-client): libssl e ICU. La imagen slim no las incluye.
FROM node:24.22.2-bookworm-slim

# DL3008: the base image fixes the Debian release; exact apt versions disappear from the mirror and break the build.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends libssl3 libicu72 ca-certificates \
 && rm -rf /var/lib/apt/lists/*

ENV PNPM_VERSION=11.1.1 \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    PNPM_HOME=/pnpm
RUN corepack enable && corepack prepare "pnpm@${PNPM_VERSION}" --activate
