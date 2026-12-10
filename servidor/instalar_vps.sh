#!/usr/bin/env bash
# Instala el servidor de Gatos vs Perros en un VPS Ubuntu nuevo (Contabo). Se corre UNA vez, como root:
#   bash <(curl -fsSL https://raw.githubusercontent.com/mainhighbridgecl-design/gatos-vs-perros/main/servidor/instalar_vps.sh)
# Para actualizar después:  cd /opt/gatos-vs-perros && git pull && cd servidor && docker compose -f docker-compose.produccion.yml up -d --force-recreate nakama
set -euo pipefail
REPO="https://github.com/mainhighbridgecl-design/gatos-vs-perros.git"
DIR="/opt/gatos-vs-perros"

echo "== 1/5 Actualizando Ubuntu"
apt-get update -y && apt-get upgrade -y
apt-get install -y git curl ufw openssl

echo "== 2/5 Instalando Docker"
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sh
fi

echo "== 3/5 Bajando el juego"
if [ -d "$DIR/.git" ]; then git -C "$DIR" pull; else git clone --depth 1 "$REPO" "$DIR"; fi
cd "$DIR/servidor"

echo "== 4/5 Claves propias (servidor/.env)"
if [ ! -f .env ]; then
  r() { openssl rand -hex 16; }
  cat > .env <<CLAVES
CLAVE_DB=$(r)
CLAVE_SERVIDOR=$(r)
CLAVE_SESION=$(r)
CLAVE_REFRESCO=$(r)
CLAVE_HTTP=$(r)
CLAVE_CONSOLA=$(r)
CONSOLA_USUARIO=admin
CONSOLA_CLAVE=$(r)
CLAVES
  chmod 600 .env
fi

echo "== 5/5 Firewall y arranque"
ufw allow OpenSSH
ufw allow 7350/tcp
ufw allow 8080/tcp          # panel de administrador (servidor/panel)
ufw allow 80/tcp            # sitio de Feral Wars (servidor/web); Caddy saca el https
ufw allow 443/tcp
ufw --force enable
docker compose -f docker-compose.produccion.yml up -d

IP=$(curl -fsS https://api.ipify.org || hostname -I | awk '{print $1}')
source .env
echo
echo "================ LISTO ================"
echo "IP del servidor:        $IP"
echo "Clave del servidor:     $CLAVE_SERVIDOR   (va dentro del juego)"
echo "Consola web:            usuario admin / clave $CONSOLA_CLAVE"
echo "Para abrir la consola:  en tu PC: ssh -L 7351:localhost:7351 root@$IP  y luego http://localhost:7351"
echo "Panel de administrador: http://$IP:8080   (clave: $CLAVE_HTTP)"
echo "Guarda estos datos. Están en $DIR/servidor/.env"
