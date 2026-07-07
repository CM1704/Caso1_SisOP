#!/usr/bin/env bash
# ============================================================
# Actividad 3: alta disponibilidad (failover).
# 1) Muestra el balanceo normal entre web1 y web2.
# 2) DETIENE web1 (simulacion de falla).
# 3) Demuestra que el servicio sigue respondiendo (solo web2).
# 4) Reinicia web1 y muestra que HAProxy lo reintegra.
#
# Capturar TODA la salida de este script como evidencia, junto
# con los logs:  docker compose logs haproxy
# ============================================================
set -euo pipefail

URL="${1:-https://localhost}"

peticiones() {
  local etiqueta="$1"
  echo "--- $etiqueta ---"
  for i in $(seq 1 6); do
    servidor=$(curl -sk --max-time 5 -o /dev/null -D - "$URL/" | grep -i '^x-servidor:' | tr -d '\r' | awk '{print $2}')
    printf "  [%s] Peticion %d -> %s\n" "$(date +%H:%M:%S)" "$i" "${servidor:-SIN RESPUESTA}"
  done
  echo
}

echo "== PRUEBA DE ALTA DISPONIBILIDAD (FAILOVER) =="
echo

peticiones "1) Estado normal: ambas instancias activas"

echo ">> Simulando falla: docker stop web1"
docker stop web1 > /dev/null
echo ">> Esperando a que los health checks de HAProxy detecten la caida (inter 2s, fall 2)..."
sleep 6
echo

peticiones "2) Con web1 CAIDO: el servicio sigue disponible (todo lo atiende web2)"

echo ">> Recuperando la instancia: docker start web1"
docker start web1 > /dev/null
echo ">> Esperando a que HAProxy lo marque UP de nuevo (rise 2)..."
sleep 12
echo

peticiones "3) Recuperado: HAProxy reintegra web1 al balanceo"

echo "== FIN. Revise tambien http://localhost:8404/stats (estado UP/DOWN) =="
