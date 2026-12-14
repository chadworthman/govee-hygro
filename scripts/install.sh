#!/bin/sh
# Build, stamp a fresh build number (WidgetKit caches widget sizes per version), install to /Applications.
set -e
cd "$(dirname "$0")/.."
xcodegen generate -q
# Signing team: $DEVELOPMENT_TEAM, or the OU of your first "Apple Development" certificate.
TEAM="${DEVELOPMENT_TEAM:-$(security find-certificate -c "Apple Development" -p 2>/dev/null \
  | openssl x509 -noout -subject 2>/dev/null | sed -n 's/.*OU=\([A-Z0-9]*\).*/\1/p')}"
[ -n "$TEAM" ] || { echo "No Apple Development certificate found; set DEVELOPMENT_TEAM" >&2; exit 1; }
xcodebuild -project GoveeHygro.xcodeproj -scheme GoveeHygro -configuration Release \
  -derivedDataPath build -allowProvisioningUpdates \
  DEVELOPMENT_TEAM="$TEAM" CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build | grep -E "error:|BUILD (SUCCEEDED|FAILED)" | sort -u
rm -rf /Applications/GoveeHygro.app
ditto build/Build/Products/Release/GoveeHygro.app /Applications/GoveeHygro.app
pkill -f GoveeHygroWidget || true
open /Applications/GoveeHygro.app
/usr/libexec/PlistBuddy -c "Print CFBundleVersion" /Applications/GoveeHygro.app/Contents/PlugIns/GoveeHygroWidget.appex/Contents/Info.plist
