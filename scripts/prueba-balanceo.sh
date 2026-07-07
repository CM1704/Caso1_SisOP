#!/usr/bin/env bash
# ============================================================
# Actividad 2: verificar el balanceo de carga.
# Hace 10 peticiones y muestra que instancia atendio cada una
# (encabezado X-Servidor que agrega la aplicacion Flask).
#
# Resultado esperado con roundrobin: alternancia web1/web2.
# ============================================================
set -euo pipefail

URL="${1:-https://localhost}"
N="${2:-10}"

echo "== Prueba de balanceo: $N peticiones a $URL =="
echo

for i in $(seq 1 "$N"); do
  servidor=$(curl -sk -o /dev/null -D - "$URL/" | grep -i '^x-servidor:' | tr -d '\r' | awk '{print $2}')
  printf "Peticion %2d -> atendida por: %s\n" "$i" "${servidor:-SIN RESPUESTA}"
done

echo
echo "== Resumen de distribucion =="
for i in $(seq 1 "$N"); do
  curl -sk -o /dev/null -D - "$URL/" | grep -i '^x-servidor:' | tr -d '\r' | awk '{print $2}'
done | sort | uniq -c
