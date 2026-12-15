#!/usr/bin/env bash
set -euo pipefail

# Update the self-hosted F-Droid repo with the latest Cognitive OS APK.
# Usage: ./scripts/update-fdroid-repo.sh [path-to-apk]
#
# If no APK path is given, builds a fresh release APK first.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
REPO_DIR="$PROJECT_DIR/fdroid-repo"
MLAUNCHER_DIR="$PROJECT_DIR/mLauncher"
KEYSTORE_DIR="$PROJECT_DIR/keystore"
ASSETS_DIR="$PROJECT_DIR/assets/apks"

export JAVA_HOME="${JAVA_HOME:-$HOME/.sdkman/candidates/java/21.0.5-tem}"
export PATH="$JAVA_HOME/bin:$HOME/.local/bin:$PATH"
export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"

APK_PATH="${1:-}"

if [ -z "$APK_PATH" ]; then
    echo "==> No APK specified, building release..."
    cd "$MLAUNCHER_DIR"

    export KEY_STORE_FILE="$KEYSTORE_DIR/cognitive-os-release.jks"
    PASS=$(cat "$KEYSTORE_DIR/keystore-password.txt")
    export KEY_STORE_PASSWORD="$PASS"
    export KEY_ALIAS="cognitive-os"
    export KEY_PASSWORD="$PASS"

    ./gradlew assembleCognitiveOsRelease --no-daemon -q
    APK_PATH="$MLAUNCHER_DIR/app/build/outputs/apk/cognitiveOs/release/app-cognitiveOs-release.apk"
    echo "    Built: $APK_PATH"

    cp "$APK_PATH" "$ASSETS_DIR/CognitiveOS-Launcher-release.apk"
fi

echo "==> Copying APK to repo..."
cp "$APK_PATH" "$REPO_DIR/repo/"

echo "==> Updating F-Droid repo index..."
cd "$REPO_DIR"
fdroid update

echo "==> Done. Repo ready to serve from: $REPO_DIR/repo/"
echo "    Repo fingerprint (SHA-256):"
fdroid update 2>&1 | grep -oP '(?<=INFO: )[\dA-F ]+' | head -1 || true
echo ""
echo "To serve locally for testing:"
echo "  cd $REPO_DIR && python3 -m http.server 8721"
echo ""
echo "To deploy to thearxfoundation.org, push the repo/ directory"
echo "to the Cloudflare Worker or static hosting."
