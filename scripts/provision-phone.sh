#!/usr/bin/env bash
set -euo pipefail

# Cognitive OS — Phone Provisioning Script
# Turns a wiped/reset Android phone into an intentional, focus-first device.
# Designed for Galaxy S10e batch provisioning but works on any Android with ADB.
#
# Prerequisites:
#   - ADB on PATH (or set ADB_PATH)
#   - USB debugging enabled on phone
#   - Phone plugged in via USB
#   - Phone already factory-reset or running target ROM
#
# Usage:
#   ./provision-phone.sh [--serial SERIAL] [--locale nz|us] [--skip-uninstall] [--dry-run]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_DIR="$PROJECT_DIR/config"
ASSETS_DIR="$PROJECT_DIR/assets"

# Defaults
ADB="${ADB_PATH:-/home/elryan/tools/platform-tools-r35.0.2-dl/platform-tools/adb}"
SERIAL=""
LOCALE="us"
SKIP_UNINSTALL=false
DRY_RUN=false

# Parse args
while [[ $# -gt 0 ]]; do
    case "$1" in
        --serial) SERIAL="$2"; shift 2 ;;
        --locale) LOCALE="$2"; shift 2 ;;
        --skip-uninstall) SKIP_UNINSTALL=true; shift ;;
        --dry-run) DRY_RUN=true; shift ;;
        -h|--help)
            echo "Usage: $0 [--serial SERIAL] [--locale nz|us] [--skip-uninstall] [--dry-run]"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

# ADB wrapper — respects serial and dry-run
adb_raw() {
    local cmd=("$ADB")
    [[ -n "$SERIAL" ]] && cmd+=(-s "$SERIAL")
    "${cmd[@]}" "$@"
}

adb_cmd() {
    if $DRY_RUN; then
        local cmd=("$ADB")
        [[ -n "$SERIAL" ]] && cmd+=(-s "$SERIAL")
        echo "[DRY RUN] ${cmd[*]} $*"
    else
        adb_raw "$@"
    fi
}

adb_shell() {
    adb_cmd shell "$@"
}

adb_shell_read() {
    adb_raw shell "$@"
}

log() {
    echo -e "\033[1;36m[cognitive-os]\033[0m $*"
}

warn() {
    echo -e "\033[1;33m[WARNING]\033[0m $*"
}

err() {
    echo -e "\033[1;31m[ERROR]\033[0m $*" >&2
}

# ─── Preflight ─────────────────────────────────────────────────────────────

if [[ -z "$LOCALE" ]]; then
    err "Locale required. Use --locale nz or --locale us"
    exit 1
fi

log "Cognitive OS Phone Provisioning"
log "Locale: $LOCALE"
echo ""

if ! command -v "$ADB" &>/dev/null; then
    err "adb not found. Set ADB_PATH or add adb to PATH."
    exit 1
fi

if ! command -v jq &>/dev/null; then
    err "jq not found. Install: sudo apt install jq"
    exit 1
fi

# Check device connection
log "Checking device connection..."
DEVICE_STATE=$(adb_raw get-state 2>/dev/null || true)
if [[ "$DEVICE_STATE" != "device" ]]; then
    err "No device detected (state: ${DEVICE_STATE:-none}). Check USB and USB debugging."
    exit 1
fi

DEVICE_MODEL=$(adb_shell_read getprop ro.product.model 2>/dev/null | tr -d '\r')
DEVICE_ANDROID=$(adb_shell_read getprop ro.build.version.release 2>/dev/null | tr -d '\r')
log "Connected: $DEVICE_MODEL (Android $DEVICE_ANDROID)"
echo ""

# Confirmation
if ! $DRY_RUN; then
    echo "This will:"
    echo "  - Remove bloatware and social media apps"
    echo "  - Install focus-oriented FOSS apps"
    echo "  - Configure digital wellbeing settings"
    echo "  - Set up resource bookmarks for locale: $LOCALE"
    echo ""
    read -rp "Continue? [y/N] " confirm
    [[ "$confirm" =~ ^[Yy]$ ]] || { log "Aborted."; exit 0; }
fi

# ─── Phase 1: Remove bloat ────────────────────────────────────────────────

if ! $SKIP_UNINSTALL; then
    log "Phase 1: Removing bloatware..."

    APPS_CONFIG="$CONFIG_DIR/apps-phone.json"
    if [[ ! -f "$APPS_CONFIG" ]]; then
        err "Missing config: $APPS_CONFIG"
        exit 1
    fi

    # Fetch installed packages once to avoid pipefail issues
    INSTALLED_PKGS=$(adb_shell_read pm list packages 2>/dev/null || true)

    remove_count=0
    for category in social_media google_bloat samsung_bloat gambling_shopping; do
        packages=$(jq -r ".remove.${category}[]? // empty" "$APPS_CONFIG" 2>/dev/null)
        for pkg in $packages; do
            [[ -z "$pkg" || "$pkg" == "_comment"* ]] && continue
            if echo "$INSTALLED_PKGS" | grep -qx "package:$pkg"; then
                log "  Removing: $pkg"
                adb_shell pm uninstall -k --user 0 "$pkg" 2>/dev/null || warn "  Failed to remove $pkg (may not be installed)"
                remove_count=$((remove_count + 1))
            fi
        done
    done
    log "  Removed $remove_count packages."
else
    log "Phase 1: Skipped (--skip-uninstall)"
fi

echo ""

# ─── Phase 2: Install FOSS apps ───────────────────────────────────────────

log "Phase 2: Installing apps..."

FDROID_APK="$ASSETS_DIR/F-Droid.apk"
if [[ -f "$FDROID_APK" ]]; then
    log "  Installing F-Droid..."
    adb_cmd install -r "$FDROID_APK" 2>/dev/null || warn "  F-Droid install failed"
else
    warn "  F-Droid APK not found at $FDROID_APK"
    warn "  Download from https://f-droid.org/F-Droid.apk and place in assets/"
    warn "  Skipping app installs that need F-Droid."
fi

# Install any APKs found in assets/apks/
APK_DIR="$ASSETS_DIR/apks"
if [[ -d "$APK_DIR" ]]; then
    for apk in "$APK_DIR"/*.apk; do
        [[ -f "$apk" ]] || continue
        log "  Installing: $(basename "$apk")"
        adb_cmd install -r "$apk" 2>/dev/null || warn "  Failed: $(basename "$apk")"
    done
else
    log "  No APKs in assets/apks/ — install apps manually via F-Droid after provisioning."
    mkdir -p "$APK_DIR"
fi

echo ""

# ─── Phase 3: Configure focus settings ────────────────────────────────────

log "Phase 3: Applying focus settings..."

FOCUS_CONFIG="$CONFIG_DIR/focus.json"
if [[ ! -f "$FOCUS_CONFIG" ]]; then
    warn "Missing focus config, skipping."
else
    # Screen timeout
    TIMEOUT=$(jq -r '.screen.timeout_ms // 60000' "$FOCUS_CONFIG")
    adb_shell settings put system screen_off_timeout "$TIMEOUT"
    log "  Screen timeout: ${TIMEOUT}ms"

    # Auto brightness
    BRIGHTNESS_MODE=$(jq -r '.screen.brightness_mode // "auto"' "$FOCUS_CONFIG")
    if [[ "$BRIGHTNESS_MODE" == "auto" ]]; then
        adb_shell settings put system screen_brightness_mode 1
        log "  Auto brightness: on"
    fi

    # Night light / blue light filter
    NIGHT_ENABLED=$(jq -r '.screen.night_light.enabled // false' "$FOCUS_CONFIG")
    if [[ "$NIGHT_ENABLED" == "true" ]]; then
        adb_shell settings put secure night_display_activated 1
        adb_shell settings put secure night_display_auto_mode 1
        NIGHT_START=$(jq -r '.screen.night_light.start_hour // 20' "$FOCUS_CONFIG")
        NIGHT_END=$(jq -r '.screen.night_light.end_hour // 7' "$FOCUS_CONFIG")
        NIGHT_TEMP=$(jq -r '.screen.night_light.temperature // 3200' "$FOCUS_CONFIG")
        adb_shell settings put secure night_display_custom_start_time "$(( NIGHT_START * 60 ))"
        adb_shell settings put secure night_display_custom_end_time "$(( NIGHT_END * 60 ))"
        adb_shell settings put secure night_display_color_temperature "$NIGHT_TEMP"
        log "  Night light: ${NIGHT_START}:00–${NIGHT_END}:00 (${NIGHT_TEMP}K)"
    fi

    # DND schedule
    DND_ENABLED=$(jq -r '.notifications.dnd_schedule.enabled // false' "$FOCUS_CONFIG")
    if [[ "$DND_ENABLED" == "true" ]]; then
        DND_START=$(jq -r '.notifications.dnd_schedule.start_hour // 22' "$FOCUS_CONFIG")
        DND_END=$(jq -r '.notifications.dnd_schedule.end_hour // 7' "$FOCUS_CONFIG")
        log "  DND schedule: ${DND_START}:00–${DND_END}:00 (configure manually — ADB DND rules vary by ROM)"
    fi
fi

echo ""

# ─── Phase 4: Set up resource bookmarks ───────────────────────────────────

log "Phase 4: Setting up resource bookmarks for locale '$LOCALE'..."

RESOURCES_CONFIG="$CONFIG_DIR/resources.json"
if [[ ! -f "$RESOURCES_CONFIG" ]]; then
    warn "Missing resources config, skipping."
else
    # Generate a bookmarks HTML file and push to device
    BOOKMARKS_HTML="/tmp/cognitive-os-resources.html"
    cat > "$BOOKMARKS_HTML" << 'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Resources</title>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: -apple-system, system-ui, sans-serif; background: #f8f7f4; color: #1a1a1a; padding: 16px; }
  h1 { font-size: 20px; margin-bottom: 16px; color: #2c2418; }
  h2 { font-size: 14px; text-transform: uppercase; letter-spacing: 2px; color: #7a3a1a; margin: 20px 0 10px; padding-bottom: 6px; border-bottom: 1px solid #ddd; }
  .card { background: #fff; border: 1px solid #e8e4dc; border-radius: 8px; padding: 14px; margin-bottom: 8px; }
  .card a { color: #2a4a6b; text-decoration: none; font-weight: 600; font-size: 15px; }
  .card a:hover { text-decoration: underline; }
  .card .desc { color: #666; font-size: 13px; margin-top: 4px; }
  .emergency { background: #fff5f5; border-color: #e8c4c4; }
  .emergency a { color: #8b2500; }
  .footer { margin-top: 24px; font-size: 11px; color: #aaa; text-align: center; }
</style>
</head>
<body>
<h1>Resources</h1>
HTMLHEAD

    for category in jobs services education finance library housing health legal transportation; do
        DISPLAY_CAT=$(echo "$category" | sed 's/^./\U&/')
        echo "<h2>$DISPLAY_CAT</h2>" >> "$BOOKMARKS_HTML"

        jq -r ".${LOCALE}.${category}[]? | \"<div class=\\\"card\\\"><a href=\\\"\\(.url)\\\">\\(.name)</a><div class=\\\"desc\\\">\\(.desc)</div></div>\"" \
            "$RESOURCES_CONFIG" >> "$BOOKMARKS_HTML" 2>/dev/null
    done

    cat >> "$BOOKMARKS_HTML" << 'HTMLFOOT'
<div class="footer">Cognitive OS — set up with care by Nielson Zoltan</div>
</body>
</html>
HTMLFOOT

    adb_cmd push "$BOOKMARKS_HTML" /sdcard/Resources.html 2>/dev/null || warn "  Failed to push bookmarks"
    log "  Pushed Resources.html to /sdcard/"

    # Create a resources shortcut note
    RESOURCES_NOTE="/tmp/cognitive-os-resources.txt"
    echo "=== RESOURCES ===" > "$RESOURCES_NOTE"
    echo "" >> "$RESOURCES_NOTE"
    echo "Open Resources.html in your browser for clickable links." >> "$RESOURCES_NOTE"
    echo "" >> "$RESOURCES_NOTE"

    for category in jobs services education finance library housing health legal transportation; do
        echo "--- $(echo "$category" | tr '[:lower:]' '[:upper:]') ---" >> "$RESOURCES_NOTE"
        jq -r ".${LOCALE}.${category}[]? | \"  \\(.name): \\(.url)\"" "$RESOURCES_CONFIG" >> "$RESOURCES_NOTE" 2>/dev/null
        echo "" >> "$RESOURCES_NOTE"
    done

    adb_cmd push "$RESOURCES_NOTE" /sdcard/Resources.txt 2>/dev/null || warn "  Failed to push resources text"
    log "  Pushed Resources.txt to /sdcard/"

    rm -f "$BOOKMARKS_HTML" "$RESOURCES_NOTE"
fi

echo ""

# ─── Phase 5: Wallpaper and welcome ───────────────────────────────────────

log "Phase 5: Branding..."

WALLPAPER="$ASSETS_DIR/wallpaper-cognitive-os.png"
if [[ -f "$WALLPAPER" ]]; then
    adb_cmd push "$WALLPAPER" /sdcard/Pictures/wallpaper.png 2>/dev/null
    log "  Wallpaper pushed. Set manually: Settings → Wallpaper → Files → wallpaper.png"
else
    log "  No wallpaper found at assets/wallpaper-cognitive-os.png (optional)"
fi

# Lock screen contact wallpaper — generated or pre-built
LOCKSCREEN_GEN="$SCRIPT_DIR/generate-lockscreen.sh"
LOCKSCREEN_IMG="$ASSETS_DIR/lockscreen-contact.png"
if command -v convert &>/dev/null && [[ -f "$LOCKSCREEN_GEN" ]]; then
    bash "$LOCKSCREEN_GEN" --output "$LOCKSCREEN_IMG" 2>/dev/null
    log "  Generated lock screen contact wallpaper"
fi
if [[ -f "$LOCKSCREEN_IMG" ]]; then
    adb_cmd push "$LOCKSCREEN_IMG" /sdcard/Pictures/lockscreen-contact.png 2>/dev/null
    log "  Pushed lockscreen-contact.png to device"
    # On AOSP devices (not Samsung) try setting directly; Samsung uses the baked-in launcher resource
    cat "$LOCKSCREEN_IMG" | adb_raw shell cmd wallpaper set-wallpaper --lock 2>/dev/null && \
        log "  Lock screen wallpaper set via cmd wallpaper" || true
fi

# Push welcome note
WELCOME="/tmp/cognitive-os-welcome.txt"
WELCOME_MSG=$(jq -r '.welcome.first_boot_message // "This device was set up to help you focus."' "$FOCUS_CONFIG" 2>/dev/null)
echo "$WELCOME_MSG" > "$WELCOME"
adb_cmd push "$WELCOME" /sdcard/Welcome.txt 2>/dev/null || true
rm -f "$WELCOME"
log "  Welcome note pushed to /sdcard/Welcome.txt"

# Device name
adb_shell "settings put global device_name 'Cognitive OS'"
log "  Device name: Cognitive OS"

# Lock screen owner info: Samsung OneUI ignores ADB writes for
# lock_screen_owner_info — must be set via Settings → Lock screen → Contact info.
# PIN is set in Phase 7 after launcher activation.
adb_shell locksettings clear 2>/dev/null || true
adb_shell locksettings set-disabled false 2>/dev/null || true
log "  Lock cleared (PIN set in Phase 7)"
warn "  MANUAL: Set contact info via Settings → Lock screen → Contact information"

# Push getting started guide
GUIDE="$ASSETS_DIR/GettingStarted.html"
if [[ -f "$GUIDE" ]]; then
    adb_cmd push "$GUIDE" /sdcard/GettingStarted.html 2>/dev/null || warn "  Failed to push getting started guide"
    log "  Getting started guide pushed to /sdcard/GettingStarted.html"
else
    log "  No getting started guide found at assets/GettingStarted.html (optional)"
fi

echo ""

# ─── Phase 6: Media scan ──────────────────────────────────────────────────

log "Phase 6: Triggering media scan..."
adb_shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Resources.html 2>/dev/null || true
adb_shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Resources.txt 2>/dev/null || true
adb_shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/Welcome.txt 2>/dev/null || true
adb_shell am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/GettingStarted.html 2>/dev/null || true

echo ""

# ─── Phase 7: Activate Cognitive OS launcher ─────────────────────────────

# Detect Cognitive OS package — release or debug
COGOS_PKG_RELEASE="org.thearxfoundation.cognitiveos.launcher"
COGOS_PKG_DEBUG="${COGOS_PKG_RELEASE}.debug"
if adb_shell_read pm list packages 2>/dev/null | grep -q "package:$COGOS_PKG_RELEASE$"; then
    COGOS_PKG="$COGOS_PKG_RELEASE"
elif adb_shell_read pm list packages 2>/dev/null | grep -q "package:$COGOS_PKG_DEBUG"; then
    COGOS_PKG="$COGOS_PKG_DEBUG"
else
    COGOS_PKG=""
fi
COGOS_ACTIVITY="$COGOS_PKG/com.github.codeworkscreativehub.mlauncher.MainActivity"

if [[ -n "$COGOS_PKG" ]]; then
    log "Phase 7: Activating Cognitive OS launcher..."

    # Launch the app to trigger ContentProvider → seeds defaults
    adb_shell am start -n "$COGOS_ACTIVITY" 2>/dev/null || true
    sleep 3

    # Set as default home
    adb_shell cmd package set-home-activity "$COGOS_ACTIVITY" 2>/dev/null || true
    log "  Set as default home"

    # Verify defaults were seeded
    SEEDED=$(adb_shell_read run-as "$COGOS_PKG" cat shared_prefs/app.mlauncher.prefs.xml 2>/dev/null | grep -c "COGNITIVE_OS_SEEDED" || true)
    if [[ "$SEEDED" -ge 1 ]]; then
        log "  Defaults seeded: HOME_LOCKED, 4 apps (F-Droid, Aurora Store, Phone, Files)"
    else
        warn "  Defaults may not have seeded — check manually"
    fi

    # Set a default PIN (recipient changes it)
    adb_shell locksettings set-pin 0000 2>/dev/null || true
    log "  PIN set to 0000 (recipient must change via Settings → Lock screen)"
else
    log "Phase 7: Cognitive OS launcher not installed — skipping activation"
fi

echo ""

# ─── Phase 8: Level 2 lockdown ───────────────────────────────────────────

log "Phase 8: Level 2 lockdown..."

# Disable Samsung launcher so it can't be switched back
SAMSUNG_LAUNCHER="com.sec.android.app.launcher"
if adb_shell_read pm list packages -e 2>/dev/null | grep -q "package:$SAMSUNG_LAUNCHER"; then
    adb_shell pm disable-user --user 0 "$SAMSUNG_LAUNCHER" 2>/dev/null && \
        log "  Disabled Samsung launcher" || warn "  Failed to disable Samsung launcher"
else
    log "  Samsung launcher already disabled or not present"
fi

# Disable developer options
adb_shell settings put global development_settings_enabled 0 2>/dev/null
log "  Developer options disabled"

# Disable Play Store (if still enabled)
PLAY_STORE="com.android.vending"
if adb_shell_read pm list packages -e 2>/dev/null | grep -q "package:$PLAY_STORE"; then
    adb_shell pm disable-user --user 0 "$PLAY_STORE" 2>/dev/null && \
        log "  Disabled Google Play Store" || warn "  Failed to disable Play Store"
fi

# Disable package installer (prevents sideloading without ADB)
# Note: Commented out — this blocks F-Droid from installing updates.
# Uncomment for maximum lockdown (only ADB can install).
# adb_shell pm disable-user --user 0 com.google.android.packageinstaller 2>/dev/null

log "  Settings lock: enabled via SETTINGS_LOCKED in launcher defaults"
log "  Recipients need PIN/biometric to access Settings through the launcher"

echo ""

# ─── Done ──────────────────────────────────────────────────────────────────

log "Provisioning complete."
echo ""
echo "Manual steps remaining:"
echo "  1. Settings → Lock screen → Contact information → enter return-to info"
echo "  2. Open GettingStarted.html in browser — walks through everything"
echo "  3. Open F-Droid → update repos → install apps from whitelist"
echo "  4. Set wallpaper (if pushed)"
echo "  5. Open browser → set Resources.html as homepage"
echo "  6. Configure DND schedule in Settings → Sound → Do Not Disturb"
echo "  7. Download offline maps for region in OsmAnd/Organic Maps"
echo "  8. Recipient changes PIN: Settings → Lock screen → Screen lock type (current: 0000)"
echo ""
log "Device: $DEVICE_MODEL | Locale: $LOCALE | $(date '+%Y-%m-%d %H:%M')"
