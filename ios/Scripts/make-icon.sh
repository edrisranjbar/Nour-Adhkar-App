#!/bin/sh
# Run on macOS from ios/ : creates 1024px AppIcon.png from repo marketing icon if present.
set -e
SRC="../marketing/nour-adhkar-v2-announcement-real-icon.png"
DST="NourAdhkar/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
if [ -f "$SRC" ]; then sips -z 1024 1024 "$SRC" --out "$DST"; echo "icon -> $DST";
else echo "Put a 1024x1024 PNG at $DST"; fi
