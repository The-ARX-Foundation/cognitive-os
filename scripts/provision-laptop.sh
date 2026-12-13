#!/usr/bin/env bash
set -euo pipefail

# Cognitive OS — Laptop Provisioning Script
# Turns a fresh Debian/Mint install into a focus-first, resource-routed machine.
#
# Run as root on a freshly installed system:
#   sudo ./provision-laptop.sh [--locale nz|us] [--dry-run]

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
CONFIG_DIR="$PROJECT_DIR/config"
ASSETS_DIR="$PROJECT_DIR/assets"

LOCALE="us"
DRY_RUN=false
TARGET_USER=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --locale) LOCALE="$2"; shift 2 ;;
        --dry-run) DRY_RUN=true; shift ;;
        --user) TARGET_USER="$2"; shift 2 ;;
        -h|--help)
            echo "Usage: sudo $0 [--locale nz|us] [--user USERNAME] [--dry-run]"
            exit 0
            ;;
        *) echo "Unknown option: $1"; exit 1 ;;
    esac
done

if [[ -z "$LOCALE" ]]; then
    echo "Locale required. Use --locale nz or --locale us"
    exit 1
fi

if [[ $EUID -ne 0 ]] && ! $DRY_RUN; then
    echo "Run as root: sudo $0 $*"
    exit 1
fi

# Auto-detect target user (first non-root human user)
if [[ -z "$TARGET_USER" ]]; then
    TARGET_USER=$(awk -F: '$3 >= 1000 && $3 < 65000 { print $1; exit }' /etc/passwd)
fi
TARGET_HOME=$(eval echo "~$TARGET_USER")

log() { echo -e "\033[1;36m[cognitive-os]\033[0m $*"; }
warn() { echo -e "\033[1;33m[WARNING]\033[0m $*"; }

run() {
    if $DRY_RUN; then
        echo "[DRY RUN] $*"
    else
        "$@"
    fi
}

log "Cognitive OS Laptop Provisioning"
log "Locale: $LOCALE | User: $TARGET_USER | Home: $TARGET_HOME"
echo ""

# ─── Phase 1: Update system ───────────────────────────────────────────────

log "Phase 1: System update..."
run apt update -qq
run apt upgrade -y -qq

# ─── Phase 2: Remove unwanted packages ────────────────────────────────────

log "Phase 2: Removing unnecessary packages..."
LAPTOP_CONFIG="$CONFIG_DIR/apps-laptop.json"

if command -v jq &>/dev/null || run apt install -y -qq jq; then
    REMOVE_PKGS=$(jq -r '.remove[]?' "$LAPTOP_CONFIG" 2>/dev/null)
    for pkg in $REMOVE_PKGS; do
        if dpkg -l "$pkg" &>/dev/null; then
            log "  Removing: $pkg"
            run apt remove -y -qq "$pkg"
        fi
    done
fi

# ─── Phase 3: Install essential packages ──────────────────────────────────

log "Phase 3: Installing packages..."

for category in essential productivity system; do
    PKGS=$(jq -r ".install.${category}[]?" "$LAPTOP_CONFIG" 2>/dev/null)
    for pkg in $PKGS; do
        log "  Installing: $pkg"
        run apt install -y -qq "$pkg" 2>/dev/null || warn "  Package not found: $pkg"
    done
done

# Flatpak apps
if command -v flatpak &>/dev/null; then
    FLATPAK_PKGS=$(jq -r '.install.flatpak[]?' "$LAPTOP_CONFIG" 2>/dev/null)
    for fpkg in $FLATPAK_PKGS; do
        log "  Flatpak: $fpkg"
        run flatpak install -y flathub "$fpkg" 2>/dev/null || warn "  Flatpak failed: $fpkg"
    done
fi

echo ""

# ─── Phase 4: Firefox policies (uBlock, privacy) ─────────────────────────

log "Phase 4: Configuring Firefox..."

FIREFOX_POLICY_DIR="/usr/lib/firefox-esr/distribution"
run mkdir -p "$FIREFOX_POLICY_DIR"

cat > /tmp/cognitive-os-policies.json << 'POLICY'
{
  "policies": {
    "ExtensionSettings": {
      "uBlock0@raymondhill.net": {
        "install_url": "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi",
        "installation_mode": "force_installed"
      },
      "jid1-MnnxcxisBPnSXQ@jetpack": {
        "install_url": "https://addons.mozilla.org/firefox/downloads/latest/privacy-badger17/latest.xpi",
        "installation_mode": "force_installed"
      },
      "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}": {
        "install_url": "https://addons.mozilla.org/firefox/downloads/latest/leechblock-ng/latest.xpi",
        "installation_mode": "force_installed"
      },
      "adnauseam@rednoise.org": {
        "install_url": "https://addons.mozilla.org/firefox/downloads/latest/adnauseam/latest.xpi",
        "installation_mode": "force_installed"
      }
    },
    "Homepage": {
      "URL": "file:///home/USER/Resources/index.html",
      "StartPage": "homepage"
    },
    "NoDefaultBookmarks": true,
    "OfferToSaveLogins": false,
    "PasswordManagerEnabled": false,
    "FirefoxHome": {
      "Search": true,
      "TopSites": false,
      "SponsoredTopSites": false,
      "Highlights": false,
      "Pocket": false,
      "SponsoredPocket": false,
      "Snippets": false
    },
    "EnableTrackingProtection": {
      "Value": true,
      "Locked": true
    },
    "SearchSuggestEnabled": false
  }
}
POLICY

# Replace USER placeholder with actual username
sed "s/USER/$TARGET_USER/g" /tmp/cognitive-os-policies.json > /tmp/cognitive-os-policies-final.json
run cp /tmp/cognitive-os-policies-final.json "$FIREFOX_POLICY_DIR/policies.json"
rm -f /tmp/cognitive-os-policies.json /tmp/cognitive-os-policies-final.json
log "  Firefox policies installed (uBlock Origin, Privacy Badger, LeechBlock NG, AdNauseam, tracking protection)"

echo ""

# ─── Phase 5: Resource bookmarks page ─────────────────────────────────────

log "Phase 5: Setting up resources..."

RESOURCES_DIR="$TARGET_HOME/Resources"
run mkdir -p "$RESOURCES_DIR"

RESOURCES_CONFIG="$CONFIG_DIR/resources.json"
RESOURCES_PAGE="$RESOURCES_DIR/index.html"

cat > "$RESOURCES_PAGE" << 'HTMLHEAD'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>Resources — Cognitive OS</title>
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: -apple-system, 'Segoe UI', system-ui, sans-serif; background: #f5f1ea; color: #1a1a1a; max-width: 800px; margin: 0 auto; padding: 32px 24px; }
  h1 { font-size: 28px; margin-bottom: 8px; color: #2c2418; }
  .subtitle { color: #888; font-size: 14px; margin-bottom: 32px; }
  h2 { font-size: 13px; text-transform: uppercase; letter-spacing: 3px; color: #7a3a1a; margin: 28px 0 14px; padding-bottom: 8px; border-bottom: 2px solid #e8e4dc; }
  .grid { display: grid; grid-template-columns: repeat(auto-fill, minmax(220px, 1fr)); gap: 12px; }
  .card { background: #fff; border: 1px solid #e8e4dc; border-radius: 8px; padding: 16px; transition: border-color 0.2s; }
  .card:hover { border-color: #7a3a1a; }
  .card a { color: #2a4a6b; text-decoration: none; font-weight: 600; font-size: 15px; display: block; }
  .card a:hover { text-decoration: underline; }
  .card .desc { color: #666; font-size: 13px; margin-top: 6px; line-height: 1.5; }
  .footer { margin-top: 48px; padding-top: 16px; border-top: 1px solid #e8e4dc; font-size: 12px; color: #bbb; text-align: center; }
  .emergency { background: #fff8f5; border-color: #d4a89a; }
  .emergency a { color: #8b2500; }
</style>
</head>
<body>
<h1>Resources</h1>
<p class="subtitle">Bookmarked for you. Click any link to open it in your browser.</p>
HTMLHEAD

for category in jobs services education finance; do
    DISPLAY_CAT=$(echo "$category" | sed 's/^./\U&/')
    echo "<h2>$DISPLAY_CAT</h2>" >> "$RESOURCES_PAGE"
    echo '<div class="grid">' >> "$RESOURCES_PAGE"

    CARD_CLASS="card"
    [[ "$category" == "services" ]] && CARD_CLASS="card emergency"

    jq -r ".${LOCALE}.${category}[]? | \"<div class=\\\"${CARD_CLASS}\\\"><a href=\\\"\\(.url)\\\" target=\\\"_blank\\\">\\(.name)</a><div class=\\\"desc\\\">\\(.desc)</div></div>\"" \
        "$RESOURCES_CONFIG" >> "$RESOURCES_PAGE" 2>/dev/null

    echo '</div>' >> "$RESOURCES_PAGE"
done

cat >> "$RESOURCES_PAGE" << 'HTMLFOOT'
<div class="footer">Cognitive OS — set up with care by Nielson Zoltan</div>
</body>
</html>
HTMLFOOT

run chown -R "$TARGET_USER:$TARGET_USER" "$RESOURCES_DIR"
log "  Resources page at $RESOURCES_PAGE"

# Desktop shortcut
DESKTOP_DIR="$TARGET_HOME/Desktop"
run mkdir -p "$DESKTOP_DIR"
cat > "$DESKTOP_DIR/Resources.desktop" << DESKTOP
[Desktop Entry]
Type=Application
Name=Resources
Comment=Jobs, services, education, and budgeting
Exec=xdg-open $RESOURCES_PAGE
Icon=web-browser
Terminal=false
Categories=Utility;
DESKTOP
run chmod +x "$DESKTOP_DIR/Resources.desktop"
run chown "$TARGET_USER:$TARGET_USER" "$DESKTOP_DIR/Resources.desktop"
log "  Desktop shortcut created"

echo ""

# ─── Phase 6: System hardening (light) ────────────────────────────────────

log "Phase 6: Basic hardening..."

# Enable firewall
if command -v ufw &>/dev/null; then
    run ufw --force enable
    run ufw default deny incoming
    run ufw default allow outgoing
    log "  Firewall enabled (deny incoming, allow outgoing)"
fi

# Enable TLP for battery life on laptops
if command -v tlp &>/dev/null; then
    run systemctl enable tlp 2>/dev/null || true
    log "  TLP enabled for battery optimization"
fi

# Redshift (night mode) autostart
AUTOSTART_DIR="$TARGET_HOME/.config/autostart"
run mkdir -p "$AUTOSTART_DIR"
# Set coordinates by locale
case "$LOCALE" in
    nz) REDSHIFT_COORDS="-41.3:174.8" ;;
    us) REDSHIFT_COORDS="37.1:-113.6" ;;
    *)  REDSHIFT_COORDS="0:0" ;;
esac

cat > "$AUTOSTART_DIR/redshift.desktop" << REDSHIFT
[Desktop Entry]
Type=Application
Name=Redshift
Exec=redshift -l $REDSHIFT_COORDS
Hidden=false
X-GNOME-Autostart-enabled=true
Comment=Blue light filter
REDSHIFT
run chown -R "$TARGET_USER:$TARGET_USER" "$AUTOSTART_DIR"
log "  Redshift autostart configured (NZ coordinates)"

echo ""

# ─── Phase 7: Welcome ─────────────────────────────────────────────────────

log "Phase 7: Welcome setup..."

# Wallpaper
WALLPAPER="$ASSETS_DIR/wallpaper-cognitive-os.png"
if [[ -f "$WALLPAPER" ]]; then
    run cp "$WALLPAPER" "$TARGET_HOME/Pictures/wallpaper.png"
    run chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/Pictures/wallpaper.png"
    log "  Wallpaper copied. Set via desktop settings."
fi

# Welcome document
cat > "$TARGET_HOME/Desktop/Welcome.txt" << 'WELCOME'
Welcome to your new computer.

This machine was set up to help you focus on what matters.

WHAT'S HERE:
  - Resources (desktop shortcut) → jobs, services, education, budgeting
  - LibreOffice → documents, spreadsheets, presentations
  - Firefox → web browser with ad blocker pre-installed
  - KeePassXC → secure password manager
  - Thunderbird → email

TIPS:
  - Your browser homepage is the Resources page
  - Blue light filter turns on automatically at night
  - No social media is installed — this is intentional
  - If you need help, check the Resources page for support services

This device was refurbished and configured with care.
— Nielson Zoltan
WELCOME
run chown "$TARGET_USER:$TARGET_USER" "$TARGET_HOME/Desktop/Welcome.txt"

echo ""

# ─── Done ──────────────────────────────────────────────────────────────────

log "Provisioning complete."
echo ""
echo "Manual steps:"
echo "  1. Set wallpaper (if copied)"
echo "  2. Test Firefox → should open Resources page"
echo "  3. Create user account password if not already set"
echo "  4. Test all installed applications"
echo "  5. Run 'apt autoremove' to clean up"
echo ""
log "Machine: $(hostname) | User: $TARGET_USER | Locale: $LOCALE | $(date '+%Y-%m-%d %H:%M')"
