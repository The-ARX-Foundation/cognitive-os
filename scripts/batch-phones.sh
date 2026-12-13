#!/usr/bin/env bash
set -euo pipefail

# Cognitive OS — Batch Phone Provisioning
# Provisions multiple phones in sequence. Plug in one at a time, or use
# --all to hit every device ADB sees at once.
#
# Usage:
#   ./batch-phones.sh [--locale nz|us] [--all]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ADB="${ADB_PATH:-/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb}"
LOCALE="us"
ALL=false
PROVISION_ARGS=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --locale) LOCALE="$2"; PROVISION_ARGS+=" --locale $2"; shift 2 ;;
        --all) ALL=true; shift ;;
        --skip-uninstall) PROVISION_ARGS+=" --skip-uninstall"; shift ;;
        -h|--help)
            echo "Usage: $0 [--locale nz|us] [--all] [--skip-uninstall]"
            echo ""
            echo "  --all    Provision all connected devices at once"
            echo "  (default) Prompt between each device — plug in, provision, unplug, repeat"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

log() { echo -e "\033[1;36m[batch]\033[0m $*"; }
separator() { echo -e "\033[1;30m────────────────────────────────────────────\033[0m"; }

PROVISIONED=0
FAILED=0
TOTAL=0

provision_device() {
    local serial="$1"
    local model
    model=$("$ADB" -s "$serial" shell getprop ro.product.model 2>/dev/null | tr -d '\r')

    log "Provisioning: $model ($serial)"
    separator

    if "$SCRIPT_DIR/provision-phone.sh" --serial "$serial" $PROVISION_ARGS; then
        PROVISIONED=$((PROVISIONED + 1))
        log "Done: $model"
    else
        FAILED=$((FAILED + 1))
        log "FAILED: $model ($serial)"
    fi
    TOTAL=$((TOTAL + 1))
    separator
    echo ""
}

if $ALL; then
    # Provision everything ADB sees right now
    SERIALS=$("$ADB" devices | awk '/\tdevice$/ { print $1 }')

    if [[ -z "$SERIALS" ]]; then
        log "No devices connected."
        exit 1
    fi

    DEVICE_COUNT=$(echo "$SERIALS" | wc -l)
    log "Found $DEVICE_COUNT device(s). Provisioning all..."
    echo ""

    for serial in $SERIALS; do
        provision_device "$serial"
    done
else
    # Interactive: one at a time
    log "Batch mode (interactive). Plug in a phone and press Enter."
    log "Type 'done' when finished."
    echo ""

    while true; do
        read -rp "Press Enter when device is connected (or 'done'): " input
        [[ "$input" == "done" ]] && break

        SERIALS=$("$ADB" devices | awk '/\tdevice$/ { print $1 }')
        if [[ -z "$SERIALS" ]]; then
            log "No device detected. Check USB debugging and cable."
            continue
        fi

        # Take the first device found
        serial=$(echo "$SERIALS" | head -1)
        provision_device "$serial"

        log "Unplug device and plug in the next one."
        echo ""
    done
fi

separator
log "Batch complete: $PROVISIONED provisioned, $FAILED failed, $TOTAL total."
