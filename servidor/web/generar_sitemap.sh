#!/bin/sh
# Genera servidor/web/sitemap.xml usando el dominio de SITIO (servidor/.env).
#
# Uso:
#   cd servidor && sh web/generar_sitemap.sh
#   cd servidor && SITIO=feralwars.duckdns.org sh web/generar_sitemap.sh
#
# Hay que ejecutarlo despues de cada cambio de dominio o de paginas.

set -e

AQUI=$(cd "$(dirname "$0")" && pwd)
RAIZ=$(dirname "$AQUI")

# 1. Sacar SITIO del entorno o del archivo .env
if [ -z "$SITIO" ] && [ -f "$RAIZ/.env" ]; then
  SITIO=$(grep -E '^SITIO=' "$RAIZ/.env" | head -n1 | cut -d= -f2- | tr -d '"'"'"' ')
fi

if [ -z "$SITIO" ]; then
  echo "Error: no hay SITIO. Ponlo en servidor/.env o pasalo asi:"
  echo "  SITIO=mi-dominio.cl sh web/generar_sitemap.sh"
  exit 1
fi

BASE="https://$SITIO"
HOY=$(date +%F)

# 2. Paginas del sitio, sin la extension .html (Caddy usa try_files)
PAGINAS="/ /novedades /privacidad /terminos /borrar-cuenta"

# 3. Escribir el sitemap
{
  echo '<?xml version="1.0" encoding="UTF-8"?>'
  echo '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
  for p in $PAGINAS; do
    case "$p" in
      /)            PRIO="1.0"; FREQ="weekly"  ;;
      /novedades)   PRIO="0.8"; FREQ="weekly"  ;;
      *)            PRIO="0.3"; FREQ="yearly"  ;;
    esac
    [ "$p" = "/" ] && RUTA="$BASE/" || RUTA="$BASE$p"
    echo "  <url>"
    echo "    <loc>$RUTA</loc>"
    echo "    <lastmod>$HOY</lastmod>"
    echo "    <changefreq>$FREQ</changefreq>"
    echo "    <priority>$PRIO</priority>"
    echo "  </url>"
  done
  echo '</urlset>'
} > "$AQUI/sitemap.xml"

# 4. Dejar la linea Sitemap de robots.txt apuntando al dominio correcto
if [ -f "$AQUI/robots.txt" ]; then
  sed -i.bak "s|^Sitemap: .*|Sitemap: $BASE/sitemap.xml|" "$AQUI/robots.txt"
  rm -f "$AQUI/robots.txt.bak"
fi

echo "Listo:"
echo "  $AQUI/sitemap.xml   ($BASE)"
echo "  $AQUI/robots.txt    (linea Sitemap actualizada)"
