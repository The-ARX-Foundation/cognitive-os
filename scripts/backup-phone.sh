#!/usr/bin/env bash
set -euo pipefail

# Cognitive OS — Phone Backup Script
# Backs up user data before provisioning. Run this FIRST.
#
# Usage:
#   ./backup-phone.sh [--serial SERIAL] [--dest /path/to/backups]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ADB="${ADB_PATH:-/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb}"
SERIAL=""
DEST=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --serial) SERIAL="$2"; shift 2 ;;
        --dest) DEST="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: $0 [--serial SERIAL] [--dest /path/to/backups]"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

adb_cmd() {
    local cmd=("$ADB")
    [[ -n "$SERIAL" ]] && cmd+=(-s "$SERIAL")
    "${cmd[@]}" "$@"
}

log() { echo -e "\033[1;36m[backup]\033[0m $*"; }
warn() { echo -e "\033[1;33m[WARNING]\033[0m $*"; }

if ! [[ -x "$ADB" ]]; then
    echo "adb not found at $ADB. Set ADB_PATH or check the path."
    exit 1
fi

# Check device
DEVICE_STATE=$(adb_cmd get-state 2>/dev/null || true)
if [[ "$DEVICE_STATE" != "device" ]]; then
    echo "No device detected. Check USB and USB debugging."
    exit 1
fi

MODEL=$(adb_cmd shell getprop ro.product.model 2>/dev/null | tr -d '\r')
SERIAL_NUM=$(adb_cmd shell getprop ro.serialno 2>/dev/null | tr -d '\r')
TIMESTAMP=$(date '+%Y%m%d-%H%M%S')

# Default destination
if [[ -z "$DEST" ]]; then
    DEST="$SCRIPT_DIR/../backups"
fi

BACKUP_DIR="$DEST/${MODEL// /_}_${SERIAL_NUM}_${TIMESTAMP}"
mkdir -p "$BACKUP_DIR"

log "Backing up $MODEL ($SERIAL_NUM)"
log "Destination: $BACKUP_DIR"
echo ""

# ─── Pull user storage ────────────────────────────────────────────────────

log "Pulling /sdcard/..."
adb_cmd pull /sdcard/ "$BACKUP_DIR/sdcard/" 2>/dev/null || warn "Failed to pull /sdcard/"

# ─── ADB backup (apps + data) ─────────────────────────────────────────────

log "Running ADB backup (apps + data)..."
log "  Confirm backup on device screen if prompted."
adb_cmd backup -f "$BACKUP_DIR/apps-data.ab" -apk -shared -all -nosystem 2>/dev/null || warn "ADB backup failed or was declined"

# ─── Device info ───────────────────────────────────────────────────────────

log "Saving device info..."
{
    echo "Model: $MODEL"
    echo "Serial: $SERIAL_NUM"
    echo "Android: $(adb_cmd shell getprop ro.build.version.release 2>/dev/null | tr -d '\r')"
    echo "Build: $(adb_cmd shell getprop ro.build.display.id 2>/dev/null | tr -d '\r')"
    echo "SDK: $(adb_cmd shell getprop ro.build.version.sdk 2>/dev/null | tr -d '\r')"
    echo "Backed up: $(date)"
    echo ""
    echo "Installed packages:"
    adb_cmd shell pm list packages 2>/dev/null | sort
} > "$BACKUP_DIR/device-info.txt"

# ─── Summary ──────────────────────────────────────────────────────────────

TOTAL_SIZE=$(du -sh "$BACKUP_DIR" 2>/dev/null | cut -f1)
log "Backup complete: $TOTAL_SIZE → $BACKUP_DIR"
echo ""
echo "Contents:"
ls -la "$BACKUP_DIR/"
