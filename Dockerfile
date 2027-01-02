# The whole platform in one image. The first word of the command chooses the service.
#
# It has Java and what the program needs: no shell, and no package that would have to be
# updated.
FROM gcr.io/distroless/java25-debian13:nonroot@sha256:1824306a43ade0e23658a606e8b6bd4422778a5e5d437cfc7c4035dce32396ca

ARG DISTRIBUTION
WORKDIR /app
COPY ${DISTRIBUTION}/fintrack.jar ${DISTRIBUTION}/typst ./
COPY ${DISTRIBUTION}/fonts ./fonts

# Java keeps what it learns from loading every service, and then starts each one in less
# time and with less memory.
USER 0
RUN ["/usr/bin/java", "-XX:+UseSerialGC", "-XX:AOTCacheOutput=/app/fintrack.aot", "-cp", "/app/fintrack.jar", "clojure.main", "-e", "(require 'fintrack.platform.compiled)"]
USER 65532

# The limit of the container decides how much a service keeps in memory. What Java itself
# used for a moment goes back to the system.
ENV TYPST_BINARY=/app/typst FONTS_DIR=/app/fonts MALLOC_ARENA_MAX=2
ENTRYPOINT ["/usr/bin/java", "-XX:+UseSerialGC", "-Xms16m", "-XX:MaxRAMPercentage=60", "-XX:TrimNativeHeapInterval=5000", "-XX:+ExitOnOutOfMemoryError", "-XX:AOTCache=/app/fintrack.aot", "-jar", "/app/fintrack.jar"]
