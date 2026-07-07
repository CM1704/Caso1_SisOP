#!/usr/bin/env bash
# ============================================================
# Prueba de rendimiento con Apache Bench (ab).
# Complementa/reemplaza a JMeter para evidencia por consola.
#
# Instalar ab si hace falta:  sudo apt install -y apache2-utils
#
# Genera dos mediciones para comparar en el informe:
#   A) 2 instancias activas
#   B) 1 sola instancia (web1 detenido)
# ============================================================
set -euo pipefail

URL="${1:-https://localhost/}"
PETICIONES="${2:-500}"
CONCURRENCIA="${3:-25}"

if ! command -v ab > /dev/null; then
  echo "ERROR: 'ab' no esta instalado. Ejecute: sudo apt install -y apache2-utils"
  exit 1
fi

echo "=================================================================="
echo " A) RENDIMIENTO CON 2 INSTANCIAS  (${PETICIONES} peticiones, concurrencia ${CONCURRENCIA})"
echo "=================================================================="
docker start web1 > /dev/null 2>&1 || true
sleep 5
ab -n "$PETICIONES" -c "$CONCURRENCIA" "$URL" | grep -E "Requests per second|Time per request|Failed requests|Transfer rate"

echo
echo "=================================================================="
echo " B) RENDIMIENTO CON 1 INSTANCIA (web1 detenido)"
echo "=================================================================="
docker stop web1 > /dev/null
sleep 6
ab -n "$PETICIONES" -c "$CONCURRENCIA" "$URL" | grep -E "Requests per second|Time per request|Failed requests|Transfer rate"

echo
echo ">> Restaurando web1..."
docker start web1 > /dev/null
echo ">> Listo. Copie ambas mediciones a la tabla de rendimiento del informe."
