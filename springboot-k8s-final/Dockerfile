# Stage 1: build the JAR (no Java or Maven needed on your own machine)
FROM maven:3.9-eclipse-temurin-17 AS build
WORKDIR /src
COPY pom.xml .
RUN mvn -q -B dependency:go-offline
COPY src ./src
RUN mvn -q -B package -DskipTests

# Stage 2: small runtime image
FROM eclipse-temurin:17-jre
WORKDIR /app
COPY --from=build /src/target/springboot-k8s-final.jar app.jar
EXPOSE 8080
ENTRYPOINT ["java", "-jar", "app.jar"]
