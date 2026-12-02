#!/usr/bin/env bash
# Builds the versioned Windows zip: TextMePlease_<version>_win64.zip
# Version comes from project.godot (application/config/version) — the single source.
# Usage: GODOT=/path/to/godot tools/build_windows.sh [out_dir]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-$(command -v godot || echo /Applications/Godot.app/Contents/MacOS/Godot)}"
VERSION=$(sed -n 's/^config\/version="\(.*\)"/\1/p' project.godot)
OUT_DIR="${1:-$HOME/Downloads/TextMePlease_builds}"
NAME="TextMePlease_${VERSION}_win64"
STAGE=$(mktemp -d)
mkdir -p "$STAGE/$NAME" "$OUT_DIR"
"$GODOT" --headless --export-release "Windows Desktop" "$STAGE/$NAME/TextMePlease.exe"
echo "$VERSION" > "$STAGE/$NAME/VERSION.txt"
(cd "$STAGE" && zip -qr "$OUT_DIR/$NAME.zip" "$NAME")
rm -rf "$STAGE"
echo "Built $OUT_DIR/$NAME.zip"
