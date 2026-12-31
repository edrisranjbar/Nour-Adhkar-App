#!/bin/sh
# Bundle Android's offline city database into the iOS app (CI / before Archive).
set -e
cd "$(dirname "$0")/.."
DST="NourAdhkar/Resources/cities.tsv"
SRC="../../app/src/main/assets/cities.tsv"
if [ -f "$SRC" ]; then cp "$SRC" "$DST"; echo "cities -> $DST (local)";
else curl -fsSL "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/cities.tsv" -o "$DST"; echo "cities -> $DST (downloaded)"; fi
ls -la "$DST"
