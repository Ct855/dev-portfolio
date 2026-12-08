# syntax=docker/dockerfile:1
# ========== 构建阶段：一次编译全部 7 个微服务 ==========
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /src
COPY settings.xml settings.xml
COPY pom.xml pom.xml
COPY auth auth
COPY archive archive
COPY flight flight
COPY maintenance maintenance
COPY battery battery
COPY inventory inventory
COPY cost cost
RUN --mount=type=cache,target=/root/.m2 mvn -s settings.xml -B -q -DskipTests package

# ========== 运行阶段：单镜像包含 7 个 jar，各微服务作为独立容器运行 ==========
FROM eclipse-temurin:17-jre
WORKDIR /app
COPY --from=build /src/auth/target/auth.jar auth.jar
COPY --from=build /src/archive/target/archive.jar archive.jar
COPY --from=build /src/flight/target/flight.jar flight.jar
COPY --from=build /src/maintenance/target/maintenance.jar maintenance.jar
COPY --from=build /src/battery/target/battery.jar battery.jar
COPY --from=build /src/inventory/target/inventory.jar inventory.jar
COPY --from=build /src/cost/target/cost.jar cost.jar
