#!/usr/bin/env bash
set -euo pipefail

# Generate a lock screen wallpaper with return-to contact info.
# Sized for 1080x2280 (Galaxy S10e), text positioned above Samsung's charging overlay.
#
# Usage:
#   ./generate-lockscreen.sh [options]
#
# Options:
#   --org NAME        Organization name (default: Switchpoint Community Resource Center)
#   --address ADDR    Street address (default: 948 N 1300 W, St. George, UT 84770)
#   --phone PHONE     Phone number (default: (435) 628-9310)
#   --branding TEXT    Branding line (default: Cognitive OS)
#   --output PATH     Output file (default: lockscreen-contact.png in script dir)
#   --width W         Image width (default: 1080)
#   --height H        Image height (default: 2280)

ORG="Switchpoint Community Resource Center"
ADDRESS="948 N 1300 W, St. George, UT 84770"
PHONE="(435) 628-9310"
BRANDING="Cognitive OS"
OUTPUT=""
WIDTH=1080
HEIGHT=2280

while [[ $# -gt 0 ]]; do
    case "$1" in
        --org)      ORG="$2"; shift 2 ;;
        --address)  ADDRESS="$2"; shift 2 ;;
        --phone)    PHONE="$2"; shift 2 ;;
        --branding) BRANDING="$2"; shift 2 ;;
        --output)   OUTPUT="$2"; shift 2 ;;
        --width)    WIDTH="$2"; shift 2 ;;
        --height)   HEIGHT="$2"; shift 2 ;;
        -h|--help)
            sed -n '2,/^$/s/^# \?//p' "$0"
            exit 0
            ;;
        *) echo "Unknown option: $1" >&2; exit 1 ;;
    esac
done

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT="${OUTPUT:-$SCRIPT_DIR/../assets/lockscreen-contact.png}"

if ! command -v convert &>/dev/null; then
    echo "Error: ImageMagick (convert) not found. Install: sudo apt install imagemagick" >&2
    exit 1
fi

convert -size "${WIDTH}x${HEIGHT}" xc:'#0a0a0a' \
  -gravity south \
  -fill '#555555' -font 'DejaVu-Sans' -pointsize 22 \
  -annotate +0+560 "$BRANDING" \
  -fill '#999999' -font 'DejaVu-Sans' -pointsize 32 \
  -annotate +0+510 "If found, please return to:" \
  -fill '#cccccc' -font 'DejaVu-Sans-Bold' -pointsize 36 \
  -annotate +0+450 "$ORG" \
  -fill '#aaaaaa' -font 'DejaVu-Sans' -pointsize 30 \
  -annotate +0+400 "$ADDRESS" \
  -fill '#bbbbbb' -font 'DejaVu-Sans' -pointsize 34 \
  -annotate +0+350 "$PHONE" \
  "$OUTPUT"

echo "$OUTPUT"
