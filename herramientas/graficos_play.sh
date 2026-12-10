#!/bin/sh
# Capturas con texto para la ficha de Google Play y la imagen para compartir en redes (og.png),
# hechas con las capturas reales de tienda/ (1920x1080). No dibuja nada nuevo.
# Uso (desde la raiz del repo):  sh herramientas/graficos_play.sh
# Salida:  tienda/play/captura_01.png .. captura_04.png (1920x1080)  y  servidor/web/img/og.png (1200x630)
# El icono (tienda/icono_512.png) y el banner (tienda/banner_1024x500.png) ya estan listos para Play.
set -e
RAIZ=$(cd "$(dirname "$0")/.." && pwd)
T="$RAIZ/tienda"
SALIDA="$T/play"
if command -v magick >/dev/null 2>&1; then IM="magick"; elif command -v convert >/dev/null 2>&1; then IM="convert"
else echo "Error: falta ImageMagick (apt install imagemagick)"; exit 1; fi
FONDO="#17121b"; ORO="#ffd35a"; CREMA="#f3e7cf"; GATOS="#e8964a"; PERROS="#528ce3"
FUENTE="Inter-Black"; FUENTE2="Inter-Bold"
$IM -list font 2>/dev/null | grep -q "Font: $FUENTE$" || { FUENTE="DejaVu-Sans-Bold"; FUENTE2="DejaVu-Sans-Bold"; }
mkdir -p "$SALIDA"

# La captura se achica a 1600x900 y queda centrada arriba; abajo, una franja con el texto (no tapa el juego)
captura() {
  $IM -size 1920x1080 xc:"$FONDO" \
    \( "$1" -resize 1600x900 -bordercolor "$ORO" -border 4 \) -gravity north -geometry +0+24 -composite \
    -gravity south -font "$FUENTE" -fill "$ORO" -pointsize 66 -annotate +0+62 "$3" \
    -font "$FUENTE2" -fill "$CREMA" -pointsize 34 -annotate +0+18 "$4" \
    -strip "$2"
  echo "ok  $(basename "$2")"
}
captura "$T/captura_1_mundo.png"        "$SALIDA/captura_01.png" "Explora un mundo de bloques" "Mundo abierto en tercera persona"
captura "$T/captura_2_battleground.png" "$SALIDA/captura_02.png" "Gatos contra perros"          "Battleground con 4 modos de juego"
captura "$T/captura_3_forja.png"        "$SALIDA/captura_03.png" "Forja tu equipo"              "Materiales de los monstruos y cartas encima"
captura "$T/captura_4_mercado.png"      "$SALIDA/captura_04.png" "Compra y vende con oro"       "Mercado entre jugadores, sin dinero real"

# og.png 1200x630 para WhatsApp y redes
$IM "$T/captura_1_mundo.png" -resize 1200x630^ -gravity center -extent 1200x630 \
  -fill "rgba(23,18,27,0.8)" -draw "rectangle 0,0 1200,630" \
  \( "$T/icono_512.png" -resize 250x250 -bordercolor "$ORO" -border 5 \) -gravity west -geometry +80+0 -composite \
  -gravity northwest -font "$FUENTE" \
  -fill "$GATOS"  -pointsize 130 -annotate +400+120 "FERAL" \
  -fill "$PERROS" -pointsize 130 -annotate +400+260 "WARS" \
  -font "$FUENTE2" -fill "$CREMA" -pointsize 36 -annotate +404+440 "Gatos contra perros · gratis · Android y PC" \
  -strip "$RAIZ/servidor/web/img/og.png"
echo "ok  servidor/web/img/og.png"
