#!/usr/bin/env bash
set -euo pipefail

# One-line installer for Vodka Legacy v0.9.2-a Vega64/GCN5 Edition (r4)
# Usage:
#   cd /path/to/Vodka-Legacy && curl -fsSL https://raw.githubusercontent.com/vinsent0loy/vodka-legacy-vega64/main/install.sh | bash

TARGET="${1:-$PWD}"
URL="https://github.com/vinsent0loy/vodka-legacy-vega64/releases/download/v0.9.2-a-vega64-r4/vodka-092a-vega64-r4-portable-2027-01-02.zip"
TS="$(date +%Y%m%d_%H%M%S)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

mkdir -p "$TARGET"
cd "$TARGET"

echo "[1/4] Backup existing files (saves in data/ and mods/ are untouched)..."
BKP="$TARGET/backups/pre-vega64-r4-$TS"
mkdir -p "$BKP"
[ -f "$TARGET/vodka.exe" ] && cp -a "$TARGET/vodka.exe" "$BKP/"
[ -f "$TARGET/profiles/gcn5-wave64-8g.env" ] && cp -a "$TARGET/profiles/gcn5-wave64-8g.env" "$BKP/"

echo "[2/4] Downloading portable release..."
curl -fL --progress-bar "$URL" -o "$TMP/release.zip"

echo "[3/4] Extracting into $TARGET..."
if command -v unzip >/dev/null 2>&1; then
    unzip -o "$TMP/release.zip" -d "$TMP/out" >/dev/null
else
    python3 -c "import zipfile; zipfile.ZipFile('$TMP/release.zip').extractall('$TMP/out')"
fi

cp -f "$TMP/out/vodka.exe" "$TARGET/vodka.exe"
mkdir -p "$TARGET/profiles"
[ -f "$TMP/out/profiles/gcn5-wave64-8g.env" ] && cp -f "$TMP/out/profiles/gcn5-wave64-8g.env" "$TARGET/profiles/gcn5-wave64-8g.env"
if [ -d "$TMP/out/scripts" ]; then
    cp -f "$TMP/out/scripts/"* "$TARGET/" 2>/dev/null || true
    chmod +x "$TARGET/"*.sh "$TARGET/"*.py 2>/dev/null || true
fi

echo "[4/4] Done!"
echo "  Backup saved to: $BKP"
echo "  Installed:       $TARGET/vodka.exe + profiles/gcn5-wave64-8g.env"
echo "  Next step:       set GAME_EXE_WIN / PROTON_DIR in play-vodka.sh, then run:"
echo "                   ./play-vodka.sh prepare --pipelines   (first time)"
echo "                   ./play-vodka.sh                       (launch game)"
