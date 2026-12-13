#!/usr/bin/env sh
# Downloads the Google Play Billing plugin into addons/google_play_billing (Linux, CI).
# Same version and checksum as tools/fetch_play_billing.cmd. Keep them equal.
set -eu
cd "$(dirname "$0")/.."
PB_VERSION="3.3.0"
PB_SHA256="20d75623d6f337f08d8283c83098b73678d5f575e39247af5a8eb80588b18568"
PB_URL="https://github.com/godot-sdk-integrations/godot-google-play-billing/releases/download/${PB_VERSION}/godot-google-play-billing.zip"
PB_DIR="addons/google_play_billing"

if [ "${1:-}" != "--force" ] && [ -f "$PB_DIR/GodotGooglePlayBilling-release.aar" ] && [ -f "$PB_DIR/GodotGooglePlayBilling-debug.aar" ]; then
	echo "Play Billing plugin $PB_VERSION already present. Use --force to download again."
	exit 0
fi

PB_TMP="$(mktemp -d)"
trap 'rm -rf "$PB_TMP"' EXIT
echo "Downloading the Play Billing plugin $PB_VERSION ..."
curl -fsSL --retry 3 -o "$PB_TMP/billing.zip" "$PB_URL"
echo "$PB_SHA256  $PB_TMP/billing.zip" | sha256sum -c -
unzip -q "$PB_TMP/billing.zip" -d "$PB_TMP"
mkdir -p "$PB_DIR"
cp "$PB_TMP"/GodotGooglePlayBilling/bin/debug/*.aar "$PB_TMP"/GodotGooglePlayBilling/bin/release/*.aar "$PB_TMP/GodotGooglePlayBilling/LICENSE" "$PB_DIR/"
echo "Play Billing plugin $PB_VERSION is in $PB_DIR"
