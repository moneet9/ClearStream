# Build the bundled React dashboard without installing Node on the runtime host.
FROM --platform=linux/amd64 node:20-alpine AS web-build
WORKDIR /workspace/web
COPY web/package.json ./package.json
RUN npm install --no-audit --no-fund
COPY web/ ./
RUN npm run build

# Package the Spring Boot application with the static dashboard in its resources.
FROM --platform=linux/amd64 maven:3.9.9-eclipse-temurin-21-alpine AS app-build
WORKDIR /workspace
COPY app/pom.xml app/pom.xml
COPY app/src app/src
COPY --from=web-build /workspace/web/dist app/src/main/resources/static
RUN mvn -B -f app/pom.xml package -DskipTests

# Minimal Java runtime image; the app runs as an unprivileged user.
FROM --platform=linux/amd64 eclipse-temurin:21-jre-alpine AS runtime
WORKDIR /app
RUN addgroup -S clearstream && adduser -S -G clearstream -u 10001 clearstream
RUN mkdir -p /app/data && chown clearstream:clearstream /app/data
COPY --from=app-build --chown=clearstream:clearstream /workspace/app/target/clearstream-1.0.0.jar /app/clearstream.jar
USER 10001:10001
EXPOSE 8080
ENV JAVA_TOOL_OPTIONS="-Xms128m -Xmx384m -XX:+UseSerialGC -XX:MaxRAMPercentage=75.0"
HEALTHCHECK --interval=20s --timeout=4s --start-period=90s --retries=6 CMD wget -q -T 3 -O /dev/null http://127.0.0.1:8080/actuator/health || exit 1
ENTRYPOINT ["java", "-jar", "/app/clearstream.jar"]
