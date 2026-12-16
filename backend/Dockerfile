# Étape 1 : compilation avec Maven (tests déjà lancés dans le pipeline)
# (image Maven officielle : pas de téléchargement de Maven pendant le build)
FROM maven:3.9-eclipse-temurin-21-alpine AS build
WORKDIR /app
COPY pom.xml ./
RUN mvn -B -q dependency:go-offline
COPY src src
RUN mvn -B -q package -DskipTests

# Étape 2 : image finale avec seulement le JRE, sans droits root
FROM eclipse-temurin:21-jre-alpine
WORKDIR /app
# Mise à jour des paquets du système (corrige les failles connues de l'image de base)
RUN apk upgrade --no-cache && addgroup -S collector && adduser -S collector -G collector
COPY --from=build /app/target/collector-api-*.jar app.jar
USER collector
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s CMD wget -qO- http://localhost:8080/actuator/health || exit 1
ENTRYPOINT ["java", "-jar", "app.jar"]
