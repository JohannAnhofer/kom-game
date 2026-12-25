# Baut den Online-Server als ein einziges Programm. Vom Hauptordner aus:
#
#     docker build -f apps/kom_server/Dockerfile -t kom-server .
#     docker run -p 8080:8080 kom-server
FROM dart:stable AS build
WORKDIR /src
COPY packages packages
COPY apps/kom_server apps/kom_server
WORKDIR /src/apps/kom_server
RUN dart pub get --enforce-lockfile
RUN dart compile exe bin/kom_server.dart -o /kom_server

FROM scratch
COPY --from=build /runtime/ /
COPY --from=build /kom_server /kom_server
EXPOSE 8080
ENTRYPOINT ["/kom_server"]
