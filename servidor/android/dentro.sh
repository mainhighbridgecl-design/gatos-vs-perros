#!/bin/bash
# Corre dentro del contenedor (lo llama compilar.sh). /proyecto = el repositorio (solo lectura), /trabajo = caché.
set -e
GODOT_VER=4.7.2
GODOT_TAG=$GODOT_VER-stable
PLANTILLAS=4.7.2.stable
HERR=commandlinetools-linux-13114758_latest.zip
SDK=/trabajo/sdk
GODOT=/trabajo/godot/Godot_v${GODOT_TAG}_linux.x86_64
P=/trabajo/proyecto

echo "== Herramientas del sistema"
apt-get update -qq >/dev/null
apt-get install -y -qq unzip wget rsync >/dev/null

if [ ! -x "$GODOT" ]; then
  echo "== Bajando Godot $GODOT_TAG"
  mkdir -p /trabajo/godot && cd /trabajo/godot
  wget -q "https://github.com/godotengine/godot/releases/download/$GODOT_TAG/Godot_v${GODOT_TAG}_linux.x86_64.zip" -O g.zip
  unzip -oq g.zip && rm g.zip
fi
if [ ! -f /trabajo/godot/plantillas/version.txt ]; then
  echo "== Bajando las plantillas de exportación (unos 1 GB)"
  cd /trabajo/godot
  wget -q "https://github.com/godotengine/godot/releases/download/$GODOT_TAG/Godot_v${GODOT_TAG}_export_templates.tpz" -O t.tpz
  rm -rf plantillas templates && unzip -q t.tpz && mv templates plantillas && rm t.tpz
fi
mkdir -p ~/.local/share/godot/export_templates
ln -sfn /trabajo/godot/plantillas ~/.local/share/godot/export_templates/$PLANTILLAS

if [ ! -x "$SDK/cmdline-tools/latest/bin/sdkmanager" ]; then
  echo "== Bajando el SDK de Android"
  mkdir -p "$SDK/cmdline-tools" && cd "$SDK/cmdline-tools"
  wget -q "https://dl.google.com/android/repository/$HERR" -O h.zip
  unzip -q h.zip && rm h.zip && rm -rf latest && mv cmdline-tools latest
fi
echo "== Paquetes del SDK"
yes | "$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" --licenses >/dev/null || true
"$SDK/cmdline-tools/latest/bin/sdkmanager" --sdk_root="$SDK" \
  "platform-tools" "build-tools;35.0.1" "platforms;android-36" "platforms;android-35" \
  "cmake;3.10.2.4988404" "ndk;28.1.13356709" >/dev/null

echo "== Ajustes de Godot (dónde está el SDK y Java)"
mkdir -p ~/.config/godot
for f in editor_settings-4.tres editor_settings-4.7.tres; do
  cat > ~/.config/godot/$f <<AJ
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/android_sdk_path = "$SDK"
export/android/java_sdk_path = "$JAVA_HOME"
AJ
done

echo "== Llave de firma"
mkdir -p /trabajo/llave
LLAVE=/trabajo/llave/feral-wars.keystore
if [ ! -f "$LLAVE" ]; then
  head -c 24 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' > /trabajo/llave/clave.txt
  keytool -genkeypair -keystore "$LLAVE" -alias feralwars -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$(cat /trabajo/llave/clave.txt)" -keypass "$(cat /trabajo/llave/clave.txt)" \
    -dname "CN=Feral Wars, O=Feral Wars, C=CL" >/dev/null 2>&1
  echo "   Llave nueva creada en /opt/feral-android/llave (guarda una copia)"
fi
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$LLAVE"
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=feralwars
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$(cat /trabajo/llave/clave.txt)"

echo "== Copiando el proyecto"
mkdir -p "$P"
rsync -a --delete --exclude .git --exclude .godot --exclude android --exclude export /proyecto/ "$P/"
if [ -n "$VERSION_CODE" ]; then
  sed -i "s/^version\/code=.*/version\/code=$VERSION_CODE/" "$P/export_presets.cfg"
fi
rm -rf "$P/android"
# Android pide las texturas también en ETC2/ASTC: solo en esta copia (el proyecto del grupo no cambia ni se
# reimporta en los PC)
if ! grep -q "import_etc2_astc" "$P/project.godot"; then
  sed -i '/^\[rendering\]/a textures/vram_compression/import_etc2_astc=true' "$P/project.godot"
fi

echo "== Importando (la primera vez tarda)"
"$GODOT" --headless --path "$P" --import >/trabajo/importar.log 2>&1 || true

echo "== Exportando el .aab (la primera vez Gradle baja lo suyo y tarda varios minutos)"
mkdir -p /trabajo/salida
rm -f /trabajo/salida/feral-wars.aab
"$GODOT" --headless --path "$P" --install-android-build-template --export-release "Android" \
  /trabajo/salida/feral-wars.aab 2>&1 | tee /trabajo/exportar.log | grep -iE "error|warn|export" || true
if [ ! -f /trabajo/salida/feral-wars.aab ]; then
  echo "!! No salió el .aab. Mira /opt/feral-android/exportar.log"
  exit 1
fi
grep -E "^version/(code|name)" "$P/export_presets.cfg"
