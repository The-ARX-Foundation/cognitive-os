#!/usr/bin/env bash
set -euo pipefail

# Download FOSS APKs from F-Droid for offline sideloading.
# Re-runnable: skips APKs that already exist with reasonable size.

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APK_DIR="$(dirname "$SCRIPT_DIR")/assets/apks"
MIN_SIZE=102400  # 100KB — anything smaller is a failed download

mkdir -p "$APK_DIR"

PACKAGES=(
    "org.mozilla.fennec_fdroid"
    "com.fsck.k9"
    "com.kunzisoft.keepass.libre"
    "org.fossify.gallery"
    "org.fossify.filemanager"
    "org.fossify.calendar"
    "org.fossify.contacts"
    "app.organicmaps"
)

NAMES=(
    "Fennec-FDroid.apk"
    "K9-Mail.apk"
    "KeePassDX.apk"
    "Fossify-Gallery.apk"
    "Fossify-FileManager.apk"
    "Fossify-Calendar.apk"
    "Fossify-Contacts.apk"
    "OrganicMaps.apk"
)

log() { echo -e "\033[1;36m[foss-apks]\033[0m $*"; }
warn() { echo -e "\033[1;33m[WARNING]\033[0m $*"; }

for i in "${!PACKAGES[@]}"; do
    pkg="${PACKAGES[$i]}"
    name="${NAMES[$i]}"
    dest="$APK_DIR/$name"

    # Skip if already downloaded
    if [[ -f "$dest" ]] && [[ $(stat -c%s "$dest" 2>/dev/null || echo 0) -ge $MIN_SIZE ]]; then
        log "  $name — already exists ($(du -h "$dest" | cut -f1)), skipping"
        continue
    fi

    log "  Fetching version info for $pkg..."
    version_code=$(curl -sf "https://f-droid.org/api/v1/packages/$pkg" \
        | jq -r '.suggestedVersionCode // .packages[0].versionCode // empty' 2>/dev/null) || true

    if [[ -z "$version_code" ]]; then
        warn "  Could not get version code for $pkg — skipping"
        continue
    fi

    url="https://f-droid.org/repo/${pkg}_${version_code}.apk"
    log "  Downloading $name (version code $version_code)..."

    if curl -fL --progress-bar -o "$dest" "$url"; then
        size=$(stat -c%s "$dest" 2>/dev/null || echo 0)
        if [[ "$size" -ge $MIN_SIZE ]]; then
            log "  ✓ $name — $(du -h "$dest" | cut -f1)"
        else
            warn "  $name downloaded but too small (${size} bytes) — removing"
            rm -f "$dest"
        fi
    else
        warn "  Failed to download $name from $url"
        rm -f "$dest"
    fi
done

echo ""
log "Done. APKs in $APK_DIR:"
ls -lh "$APK_DIR"/*.apk 2>/dev/null | awk '{print "  " $NF " (" $5 ")"}'
