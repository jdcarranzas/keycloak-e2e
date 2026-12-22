# Java: Maven and JDK to compile the tests, google-java-format to check their format (KC-05).
FROM maven:3.9.11-eclipse-temurin-21@sha256:6fdc855a6ed81d288ca7ca37ac6ff5e9308b612485c0801d70b25a858c83d237
ARG GJF_VERSION=1.28.0
ARG GJF_SHA256=32342e7c1b4600f80df3471da46aee8012d3e1445d5ea1be1fb71289b07cc735
ADD --checksum=sha256:${GJF_SHA256} --chmod=644 \
    https://github.com/google/google-java-format/releases/download/v${GJF_VERSION}/google-java-format-${GJF_VERSION}-all-deps.jar \
    /opt/google-java-format.jar
WORKDIR /repo
