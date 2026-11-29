#!/bin/sh
# Inicia la API en http://localhost:8081/API_Calificaciones/api
cd "$(dirname "$0")"
if [ ! -f .env ]; then
  gen() { LC_ALL=C tr -dc 'A-Za-z0-9' </dev/urandom | head -c 20; }
  {
    echo "MYSQL_ROOT_PASSWORD=$(gen)"
    echo "MYSQL_PASSWORD=$(gen)"
    echo "BOOTSTRAP_PASSWORD=Coord$(gen)"
    echo "DEMO_PASSWORD=Demo$(gen)"
  } > .env
  echo "Claves generadas en BackendMac/.env"
fi
docker compose up -d --build
echo "Esperando a la API..."
for i in $(seq 1 60); do
  curl -sf http://localhost:8081/API_Calificaciones/api/salud >/dev/null && echo "API lista" && break
  sleep 3
done
grep -E 'BOOTSTRAP_PASSWORD|DEMO_PASSWORD' .env
