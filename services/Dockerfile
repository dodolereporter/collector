# Image d'un microservice Spring Boot. Une seule recette pour les 4 services :
#   docker build --build-arg SERVICE=catalog -t collector-catalog services
ARG SERVICE

# Étape 1 : compilation avec Maven (tests déjà lancés dans le pipeline)
FROM maven:3.9-eclipse-temurin-21-alpine AS build
ARG SERVICE
WORKDIR /app
COPY pom.xml ./
COPY identity/pom.xml identity/
COPY catalog/pom.xml catalog/
COPY order/pom.xml order/
COPY notification/pom.xml notification/
# Le cache Maven est gardé entre deux builds (plus rapide)
RUN --mount=type=cache,target=/root/.m2 mvn -B -q -pl ${SERVICE} -am dependency:go-offline
COPY ${SERVICE}/src ${SERVICE}/src
RUN --mount=type=cache,target=/root/.m2 mvn -B -q -pl ${SERVICE} -am package -DskipTests

# Étape 2 : image finale avec seulement le JRE, sans droits root
FROM eclipse-temurin:21-jre-alpine
ARG SERVICE
WORKDIR /app
# Mise à jour des paquets du système (corrige les failles connues de l'image de base)
RUN apk upgrade --no-cache && addgroup -S -g 10001 collector && adduser -S -u 10001 -G collector collector
COPY --from=build /app/${SERVICE}/target/app.jar app.jar
USER 10001
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://localhost:8080/actuator/health/liveness || exit 1
ENTRYPOINT ["java", "-jar", "app.jar"]
