#!/bin/sh
# fetch-quran.sh — bundle the Android Quran assets into the iOS app.
#
# Run from anywhere (CI or a Mac) before archiving:
#   sh ios/Scripts/fetch-quran.sh
#
# Downloads the same files Android ships in app/src/main/assets/quran/
# into ios/NourAdhkar/Resources/quran/, so the released app reads the
# Quran fully offline (QuranDataService prefers bundled, then cache,
# then network). Files already present with a sane size are kept;
# set FORCE=1 to re-download everything.
#
# Deliberately NOT fetched:
#   - assets/quran/tafsir/  (nine nested tafsir directories; large, and
#     iOS has no tafsir reader yet — add explicitly when it does)
#   - assets/cities.tsv     (city search is handled separately)
#
# Overrides:
#   QURAN_ASSETS_BASE  base URL of the quran assets directory
#                      (default: raw.githubusercontent.com .../main/...)
#   FORCE=1            re-download even if a valid copy exists
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
DEST="$SCRIPT_DIR/../NourAdhkar/Resources/quran"
BASE="${QURAN_ASSETS_BASE:-https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran}"
FORCE="${FORCE:-0}"

command -v curl >/dev/null 2>&1 || { echo "error: curl is required" >&2; exit 1; }
mkdir -p "$DEST"

# name:min_bytes — minimums guard against truncated downloads or HTML
# error pages being bundled as if they were the real asset. Real sizes
# (Android, feat/ios-swiftui): tanzil 1541387, fa-khorramdel 2428989,
# fa-islamhouse 1603384, ar-muyassar 2530469, en-rowwad 1141446,
# ur-junagarhi 1461160, ckb-bamoki 1683402, kfgqpc-hafs 1370408,
# madani-display 1468305, madani-lines 28623, page-index 21099,
# notices/licenses 1092-5214.
FILES="
tanzil-uthmani.xml:1000000
translation-fa-khorramdel.txt:1500000
translation-fa-islamhouse.txt:1000000
translation-ar-muyassar.txt:1500000
translation-en-rowwad.txt:700000
translation-ur-junagarhi.txt:900000
translation-ckb-bamoki.txt:1000000
kfgqpc-hafs.txt:900000
madani-display.txt:900000
madani-lines.json:10000
page-index.json:10000
digital-khatt-old-madina-OFL.txt:1000
madani-header-art-NOTICE.txt:1000
madani-layout-LICENSE.txt:500
"

file_size() {
    # Portable byte size (macOS + Linux).
    wc -c < "$1" | tr -d ' '
}

total=0
for entry in $FILES; do
    name=${entry%%:*}
    min=${entry##*:}
    out="$DEST/$name"
    if [ "$FORCE" != "1" ] && [ -f "$out" ]; then
        size=$(file_size "$out")
        if [ "$size" -ge "$min" ]; then
            echo "keep   $name ($size bytes)"
            total=$((total + size))
            continue
        fi
        echo "redo   $name (existing $size bytes < $min)"
    fi
    tmp="$out.tmp"
    echo "fetch  $BASE/$name"
    curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
        -o "$tmp" "$BASE/$name"
    size=$(file_size "$tmp")
    if [ "$size" -lt "$min" ]; then
        echo "error: $name downloaded only $size bytes (expected >= $min); not bundling" >&2
        rm -f "$tmp"
        exit 1
    fi
    # Cheap content sanity: JSON must look like JSON, XML like XML.
    case "$name" in
        *.json)
            head -c 64 "$tmp" | grep -q '[{[]' || {
                echo "error: $name does not look like JSON; not bundling" >&2
                rm -f "$tmp"; exit 1; }
            ;;
        *.xml)
            head -c 512 "$tmp" | grep -q '<?xml\|<quran' || {
                echo "error: $name does not look like the Tanzil XML; not bundling" >&2
                rm -f "$tmp"; exit 1; }
            ;;
    esac
    mv "$tmp" "$out"
    echo "ok     $name ($size bytes)"
    total=$((total + size))
done

echo "Quran assets ready in $DEST ($total bytes total)."
echo "Note: keep the licence/notice .txt files bundled with the texts."

# Tafsir: 9 collections x 114 surahs (same as Android assets/quran/tafsir)
if [ "${TAFSIR:-1}" = "1" ]; then
  for t in fa_mokhtasar fa_saadi ar_mokhtasar ar_saadi ar_ibn_kathir ar_jalalayn ar_baghawi ar_qurtubi ar_tabari; do
    mkdir -p "NourAdhkar/Resources/quran/tafsir/$t"
    seq 1 114 | xargs -P 8 -I{} sh -c '
      dst="NourAdhkar/Resources/quran/tafsir/'"$t"'/{}.txt"
      [ -s "$dst" ] && exit 0
      curl -fsSL "https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/assets/quran/tafsir/'"$t"'/{}.txt" -o "$dst" || echo "tafsir fetch failed: '"$t"'/{}"
    '
  done
  echo "tafsir -> NourAdhkar/Resources/quran/tafsir"
fi
