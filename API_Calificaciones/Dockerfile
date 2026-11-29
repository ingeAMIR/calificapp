FROM tomcat:11.0.27-jdk21-temurin AS build
WORKDIR /app
COPY lib ./lib
COPY src/java ./src
COPY web ./web
COPY database/schema.sql ./schema.sql
RUN mkdir -p out/WEB-INF/classes out/WEB-INF/lib \
 && find src -name '*.java' > sources.txt \
 && javac -encoding UTF-8 --release 21 -cp 'lib/*:/usr/local/tomcat/lib/servlet-api.jar' -d out/WEB-INF/classes @sources.txt \
 && cp lib/*.jar out/WEB-INF/lib/ \
 && cp -R web/. out/ \
 && cp schema.sql out/WEB-INF/classes/

FROM tomcat:11.0.27-jdk21-temurin
RUN rm -rf /usr/local/tomcat/webapps/*
COPY --from=build /app/out /usr/local/tomcat/webapps/API_Calificaciones
ENV PORT=8080
ENV JAVA_OPTS="-XX:MaxRAMPercentage=70.0 -Dfile.encoding=UTF-8 -Duser.timezone=UTC"
EXPOSE 8080
CMD ["sh", "-c", "sed -i \"s/port=\\\"8080\\\"/port=\\\"${PORT}\\\"/\" conf/server.xml && catalina.sh run"]
