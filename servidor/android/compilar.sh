#!/bin/bash
# Compila Feral Wars para Google Play (archivo .aab firmado), en el VPS, dentro de un contenedor de Docker.
# Uso (en el VPS):   bash /opt/gatos-vs-perros/servidor/android/compilar.sh [version_code]
#   version_code: 1 la primera vez; cada versión nueva que se sube a Google Play necesita uno mayor (2, 3...).
# Resultado:   /opt/feral-android/salida/feral-wars.aab
# La llave de firma se crea la primera vez en /opt/feral-android/llave/ (¡guardar una copia! sin ella no se puede
# actualizar el juego en Google Play). Lo que se baja (Godot, plantillas, SDK de Android) queda en
# /opt/feral-android para que la próxima vez sea rápido.
set -e
REPO="$(cd "$(dirname "$0")/../.." && pwd)"
TRABAJO=/opt/feral-android
mkdir -p "$TRABAJO"
docker run --rm \
  -v "$REPO":/proyecto:ro \
  -v "$TRABAJO":/trabajo \
  -e VERSION_CODE="${1:-}" \
  eclipse-temurin:17-jdk \
  bash /proyecto/servidor/android/dentro.sh
echo
echo "Listo: $TRABAJO/salida/feral-wars.aab"
ls -la "$TRABAJO/salida/"
