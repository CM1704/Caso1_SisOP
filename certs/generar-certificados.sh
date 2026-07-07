#!/usr/bin/env bash
# ============================================================
# Actividad 4: genera un certificado TLS AUTOFIRMADO para el
# laboratorio y lo empaqueta en el formato que espera HAProxy
# (certificado + llave privada concatenados en un solo .pem).
#
# Uso:  bash certs/generar-certificados.sh
# ============================================================
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "[1/3] Generando llave privada y certificado autofirmado (valido 365 dias)..."
openssl req -x509 -newkey rsa:2048 -nodes -days 365 \
  -keyout "$DIR/key.pem" \
  -out "$DIR/cert.pem" \
  -subj "/C=CR/ST=San Jose/L=San Jose/O=Universidad Latina/OU=BISOF-18/CN=localhost"

echo "[2/3] Concatenando cert + llave en haproxy.pem (formato requerido por HAProxy)..."
cat "$DIR/cert.pem" "$DIR/key.pem" > "$DIR/haproxy.pem"

# Nota: 644 solo por ser un laboratorio (el usuario 'haproxy' del contenedor
# debe poder leer el archivo montado). En produccion la llave se protege
# con permisos restrictivos y un usuario/grupo dedicado.
chmod 644 "$DIR/haproxy.pem"

echo "[3/3] Listo. Archivos generados en: $DIR"
ls -l "$DIR"/*.pem
