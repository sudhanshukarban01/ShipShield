# Stage 1 - Extract application layers

FROM eclipse-temurin:17-jre-noble AS extractor

WORKDIR /app

COPY target/shipshield-*.jar app.jar

RUN java -Djarmode=tools -jar app.jar extract \
    --layers --destination extracted


# Stage 2 - Runtime environment

FROM eclipse-temurin:17-jre-noble

WORKDIR /app

COPY --from=extractor /app/extracted/dependencies/ ./
COPY --from=extractor /app/extracted/spring-boot-loader/ ./
COPY --from=extractor /app/extracted/snapshot-dependencies/ ./
COPY --from=extractor /app/extracted/application/ ./

USER 10001:10001

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]