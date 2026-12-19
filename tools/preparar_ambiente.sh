#!/bin/bash
# Prepara um contêiner Linux (Ubuntu 24.04) para desenvolver o RUMO AO ESTRELATO MOBILE:
#   - Godot 4.8 oficial (headless), em /opt/godot, com o atalho `godot`;
#   - modelos de export Android do Godot 4.8;
#   - Java 21, apksigner, aapt, zipalign e xvfb (pacotes do Ubuntu);
#   - pasta do SDK Android mínima que o export do Godot exige;
#   - chave de DEPURAÇÃO e configurações do editor (caminhos do SDK e do Java).
# Não cria nem baixa a chave de RELEASE: ela é privada e fica fora do repositório.
# Pode rodar mais de uma vez: cada passo pula o que já existe.
# Variáveis opcionais (para testar em outra pasta): GODOT_DIR, BIN_DIR, GODOT_DATA, GODOT_CONFIG, SDK_DIR.
set -euo pipefail

GV="4.8"
GM="$(echo "$GV" | cut -d. -f1,2)"   # versão curta (4.8) usada no nome das configurações do editor
GODOT_DIR="${GODOT_DIR:-/opt/godot}"
BIN_DIR="${BIN_DIR:-/usr/local/bin}"
GODOT_DATA="${GODOT_DATA:-/root/.local/share/godot}"
GODOT_CONFIG="${GODOT_CONFIG:-/root/.config/godot}"
SDK_DIR="${SDK_DIR:-/root/android-sdk}"
REL="https://github.com/godotengine/godot/releases/download/${GV}-stable"
JAVA_HOME_DIR="/usr/lib/jvm/java-21-openjdk-amd64"

echo "[1/6] Pacotes do sistema (Java 21, apksigner, aapt, zipalign, xvfb, unzip)"
if ! command -v apksigner >/dev/null || ! command -v zipalign >/dev/null || ! command -v xvfb-run >/dev/null || [ ! -x "$JAVA_HOME_DIR/bin/java" ]; then
	export DEBIAN_FRONTEND=noninteractive
	apt-get update -q
	apt-get install -y -q openjdk-21-jdk-headless apksigner aapt zipalign xvfb unzip
fi

echo "[2/6] Godot ${GV}"
if [ ! -x "$GODOT_DIR/Godot_v${GV}-stable_linux.x86_64" ]; then
	mkdir -p "$GODOT_DIR"
	curl -fsSL -o "$GODOT_DIR/godot.zip" "$REL/Godot_v${GV}-stable_linux.x86_64.zip"
	unzip -oq "$GODOT_DIR/godot.zip" -d "$GODOT_DIR"
	rm -f "$GODOT_DIR/godot.zip"
fi
mkdir -p "$BIN_DIR"
ln -sf "$GODOT_DIR/Godot_v${GV}-stable_linux.x86_64" "$BIN_DIR/godot"
"$BIN_DIR/godot" --version

echo "[3/6] Modelos de export Android"
TPL="$GODOT_DATA/export_templates/${GV}.stable"
if [ ! -f "$TPL/android_release.apk" ] || [ ! -f "$TPL/android_debug.apk" ]; then
	mkdir -p "$TPL"
	TMP="$(mktemp -d)"
	curl -fsSL -o "$TMP/tpl.tpz" "$REL/Godot_v${GV}-stable_export_templates.tpz"
	unzip -oq -j "$TMP/tpl.tpz" "templates/android_debug.apk" "templates/android_release.apk" "templates/version.txt" -d "$TPL"
	rm -rf "$TMP"
fi
ls "$TPL"

echo "[4/6] SDK Android mínimo (ferramentas do Ubuntu)"
BT="$SDK_DIR/build-tools/34.0.0"
mkdir -p "$BT" "$SDK_DIR/platform-tools" "$SDK_DIR/cmdline-tools/latest/bin"
for f in aapt aapt2 apksigner apksigner.jar zipalign lib; do
	if [ -e "/usr/lib/android-sdk/build-tools/debian/$f" ]; then ln -sfn "/usr/lib/android-sdk/build-tools/debian/$f" "$BT/$f"; fi
done
# O export não usa o adb (não há celular aqui); o Godot só exige que o arquivo exista.
[ -x "$SDK_DIR/platform-tools/adb" ] || printf '#!/bin/sh\necho "Android Debug Bridge version 1.0.41"\n' > "$SDK_DIR/platform-tools/adb"
[ -x "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager" ] || printf '#!/bin/sh\nexit 0\n' > "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"
chmod +x "$SDK_DIR/platform-tools/adb" "$SDK_DIR/cmdline-tools/latest/bin/sdkmanager"

echo "[5/6] Chave de depuração"
KS="$GODOT_DATA/keystores"
mkdir -p "$KS"
if [ ! -f "$KS/debug.keystore" ]; then
	"$JAVA_HOME_DIR/bin/keytool" -genkeypair -v -keystore "$KS/debug.keystore" -storepass android -alias androiddebugkey \
		-keypass android -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null 2>&1
fi

echo "[6/6] Configurações do editor (caminhos do SDK e do Java)"
mkdir -p "$GODOT_CONFIG"
ES="$GODOT_CONFIG/editor_settings-${GM}.tres"
if [ ! -f "$ES" ] || ! grep -q "export/android/android_sdk_path" "$ES"; then
	[ -f "$ES" ] || printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$ES"
	cat >> "$ES" <<EOF
export/android/android_sdk_path = "$SDK_DIR"
export/android/java_sdk_path = "$JAVA_HOME_DIR"
export/android/debug_keystore = "$KS/debug.keystore"
export/android/debug_keystore_user = "androiddebugkey"
export/android/debug_keystore_pass = "android"
EOF
fi

echo "Ambiente pronto. Para o APK de release, falta só a chave de release (fora do repositório)."
