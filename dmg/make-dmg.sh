#!/bin/sh
# Builds winman.dmg, the drag-to-Applications disk image, from a notarized
# winman.app, and signs it with the Developer ID certificate.
# Needs dmgbuild (pip install dmgbuild).
# Usage: dmg/make-dmg.sh path/to/winman.app [output.dmg]
set -e
APP="$1"
OUT="${2:-winman.dmg}"
DIR=$(cd "$(dirname "$0")" && pwd)
[ -d "$APP" ] || { echo "Usage: $0 path/to/winman.app [output.dmg]" >&2; exit 1; }
rm -f "$OUT"
dmgbuild -s "$DIR/settings.py" -D app="$APP" -D background="$DIR/background.tiff" winman "$OUT"
codesign --sign "Developer ID Application" --timestamp "$OUT"
