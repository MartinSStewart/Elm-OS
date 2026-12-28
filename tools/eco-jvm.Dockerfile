
# ---- Elm OS: what `make dev-jvm` needs to turn eco's MLIR into a jar. tools/build-patched-eco.sh adds
# this to the end of eco's docker/static-build.Dockerfile, whose eco-builder stage has eco's source and
# every tool but the JDK. (eco's own docker/jvm-build.Dockerfile builds the whole compiler a second time.)
FROM eco-builder AS eco-jvm-builder
RUN set -eu; apk add --no-cache curl; . deps/versions.env; \
    curl -fsSL --retry 3 -o /tmp/jdk.tgz "https://github.com/adoptium/temurin${JDK_FEATURE}-binaries/releases/download/jdk-$(echo "$JDK_VERSION" | sed 's/+/%2B/')/OpenJDK${JDK_FEATURE}U-jdk_x64_alpine-linux_hotspot_$(echo "$JDK_VERSION" | tr + _).tar.gz"; \
    echo "$JDK_SHA256_ALPINE_X64  /tmp/jdk.tgz" | sha256sum -c -; \
    mkdir -p /opt/jdk; tar -xzf /tmp/jdk.tgz -C /opt/jdk --strip-components=1; rm /tmp/jdk.tgz
RUN cmake --preset release-jvm -DECO_JDK_HOME=/opt/jdk -DECO_NATIVE_BACKEND=OFF -DECO_STATIC=OFF \
      -DECO_STATIC_MUSL=OFF -DPNPM_EXECUTABLE=/bin/true -DGNU_TIME_EXECUTABLE=/bin/true \
 && cmake --build build-static-jvm --target eco-jvmc jvm-runtime \
 && strip build-static-jvm/runtime/src/codegen/jvm/eco-jvmc

FROM scratch AS eco-jvm
COPY --from=eco-jvm-builder /eco/build-static-jvm/runtime/src/codegen/jvm/eco-jvmc /
COPY --from=eco-jvm-builder /eco/build-static-jvm/jvm/eco-runtime.jar /
COPY --from=eco-jvm-builder /eco/test/jvm/eco-jvm-profile.json /
