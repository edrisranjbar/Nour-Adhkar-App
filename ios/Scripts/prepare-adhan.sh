#!/bin/sh
# prepare-adhan.sh — bundle the Android adhan recordings into the iOS app.
#
# Run from anywhere (CI or a Mac) before archiving:
#   sh ios/Scripts/prepare-adhan.sh
#
# Android bundles seven recordings in app/src/main/res/raw/ (provenance:
# licenses/adhan-audio.md). This script:
#   1. copies all seven MP3s to ios/NourAdhkar/Resources/adhan/ for
#      in-app playback (AdhanPlayer in Services/AudioService.swift), and
#   2. converts the default 13.7-second excerpt (adhan_hayya_salah.mp3)
#      to ios/NourAdhkar/adhan.caf in the bundle root — iOS custom
#      notification sounds must be .caf/.aiff/.wav, <= 30 seconds, in the
#      bundle root (or Library/Sounds). AdhanPlayer.notificationSound
#      then returns UNNotificationSound(named: "adhan.caf") instead of
#      .default; Notifications.swift must use it for prayer alerts.
#
# Source: a local checkout's ../app/src/main/res/raw when present
# (running inside the repo), otherwise raw.githubusercontent.com.
#
# Overrides:
#   ADHAN_RAW_DIR   directory containing adhan_*.mp3
#   ADHAN_BASE_URL  base URL of the raw/ directory on GitHub
#   REQUIRE_CAF=1   fail if adhan.caf cannot be created (release CI);
#                   default is to warn (afconvert is macOS-only, so a
#                   Linux CI can still copy the MP3s)
set -eu

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
APP_DIR="$SCRIPT_DIR/../NourAdhkar"
DEST="$APP_DIR/Resources/adhan"
CAF_OUT="$APP_DIR/adhan.caf"
BASE="${ADHAN_BASE_URL:-https://raw.githubusercontent.com/edrisranjbar/Nour-Adhkar-App/main/app/src/main/res/raw}"
REQUIRE_CAF="${REQUIRE_CAF:-0}"

# Android res/raw sizes: hayya_salah 55293 (13.7s excerpt, default),
# makkah 492824, madinah 379784, alafasy 1931082, abdulbasit 489872,
# dossary 1462921, qatami 530748.
FILES="
adhan_hayya_salah.mp3:30000
adhan_makkah.mp3:200000
adhan_madinah.mp3:200000
adhan_alafasy.mp3:900000
adhan_abdulbasit.mp3:200000
adhan_dossary.mp3:700000
adhan_qatami.mp3:200000
"

# Locate a local raw/ directory if we are inside the repo checkout.
RAW_DIR="${ADHAN_RAW_DIR:-}"
if [ -z "$RAW_DIR" ]; then
    for candidate in \
        "$SCRIPT_DIR/../../app/src/main/res/raw" \
        "$SCRIPT_DIR/../app/src/main/res/raw"; do
        if [ -f "$candidate/adhan_hayya_salah.mp3" ]; then
            RAW_DIR="$candidate"
            break
        fi
    done
fi

mkdir -p "$DEST"
for entry in $FILES; do
    name=${entry%%:*}
    min=${entry##*:}
    out="$DEST/$name"
    if [ -n "$RAW_DIR" ]; then
        [ -f "$RAW_DIR/$name" ] || { echo "error: $RAW_DIR/$name not found" >&2; exit 1; }
        cp "$RAW_DIR/$name" "$out"
        echo "copy   $name (from $RAW_DIR)"
    else
        command -v curl >/dev/null 2>&1 || { echo "error: curl is required (no local raw/ found)" >&2; exit 1; }
        echo "fetch  $BASE/$name"
        curl -fL --retry 3 --retry-delay 2 --connect-timeout 20 \
            -o "$out.tmp" "$BASE/$name"
        mv "$out.tmp" "$out"
    fi
    size=$(wc -c < "$out" | tr -d ' ')
    if [ "$size" -lt "$min" ]; then
        echo "error: $name is only $size bytes (expected >= $min); refusing to bundle" >&2
        rm -f "$out"
        exit 1
    fi
    echo "ok     $name ($size bytes)"
done

# --- Notification sound: adhan.caf from the short default excerpt -------
SRC="$DEST/adhan_hayya_salah.mp3"
caf_ok=0
if command -v afconvert >/dev/null 2>&1; then
    # CAF container, 16-bit little-endian PCM, 44.1 kHz.
    if afconvert -f caff -d LEI16@44100 "$SRC" "$CAF_OUT"; then caf_ok=1; fi
elif command -v ffmpeg >/dev/null 2>&1; then
    # Same result on Linux CI; -t 29 is a hard guard under iOS's 30s cap
    # (the excerpt itself is 13.7s, so nothing is actually trimmed).
    if ffmpeg -y -v error -i "$SRC" -t 29 -c:a pcm_s16le -ar 44100 "$CAF_OUT"; then caf_ok=1; fi
fi
if [ "$caf_ok" = "1" ] && [ -s "$CAF_OUT" ]; then
    echo "ok     adhan.caf ($(wc -c < "$CAF_OUT" | tr -d ' ') bytes) -> $CAF_OUT"
else
    rm -f "$CAF_OUT"
    echo "warning: adhan.caf not created (need afconvert on macOS or ffmpeg, and a valid MP3)." >&2
    echo "         In-app adhan playback still works from the MP3s, but prayer" >&2
    echo "         notifications will use the default iOS sound." >&2
    if [ "$REQUIRE_CAF" = "1" ]; then
        echo "error: REQUIRE_CAF=1 and adhan.caf could not be created" >&2
        exit 1
    fi
fi

# Optional duration check so a swapped-in long file can never silently
# break the notification sound (iOS ignores/falls back over 30s).
if [ -f "$CAF_OUT" ] && command -v ffprobe >/dev/null 2>&1; then
    dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$CAF_OUT" || echo "")
    case "$dur" in
        ""|*[!0-9.]*) echo "note: could not probe adhan.caf duration" ;;
        *)
            over=$(awk -v d="$dur" 'BEGIN { print (d > 30) ? 1 : 0 }')
            if [ "$over" = "1" ]; then
                echo "error: adhan.caf is ${dur}s; iOS notification sounds must be <= 30s" >&2
                exit 1
            fi
            echo "ok     adhan.caf duration ${dur}s (<= 30s)"
            ;;
    esac
fi

echo "Adhan audio ready: MP3s in $DEST, notification sound at $CAF_OUT (if created)."
