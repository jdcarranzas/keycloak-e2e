# D2 consumer contract (REQ-09): same Node and pnpm as verification/integration/docker/ui-contract, base by digest (KC-06).
# libssl and ICU: Kiota (.NET) generates keycloak-admin-client/src/generated, which the client imports.
FROM node:24.22.2-bookworm-slim@sha256:01d566e8d94d8c619591d78652babfccd3c6992a3dffa9ed5ab39e11cf6c70e9
# DL3008: the base image fixes the Debian release; exact apt versions disappear from the mirror and break the build.
# hadolint ignore=DL3008
RUN apt-get update \
 && apt-get install -y --no-install-recommends libssl3 libicu72 ca-certificates \
 && rm -rf /var/lib/apt/lists/*
ENV PNPM_VERSION=11.1.1 \
    COREPACK_ENABLE_DOWNLOAD_PROMPT=0 \
    PNPM_HOME=/pnpm \
    COREPACK_HOME=/opt/corepack \
    CI=true \
    HUSKY=0
# pnpm cached where any user can read it: on Linux the contract runs as the calling user (scripts/contract-consumer.sh).
RUN corepack enable && corepack prepare "pnpm@${PNPM_VERSION}" --activate && chmod -R a+rX /opt/corepack
WORKDIR /workspace/keycloak/js
