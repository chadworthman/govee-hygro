#!/bin/sh
# Build, stamp a fresh build number (WidgetKit caches widget sizes per version), install to /Applications.
set -e
cd "$(dirname "$0")/.."
xcodegen generate -q
xcodebuild -project GoveeHygro.xcodeproj -scheme GoveeHygro -configuration Release \
  -derivedDataPath build -allowProvisioningUpdates \
  CURRENT_PROJECT_VERSION="$(date +%Y%m%d%H%M%S)" build | grep -E "error:|BUILD (SUCCEEDED|FAILED)" | sort -u
rm -rf /Applications/GoveeHygro.app
ditto build/Build/Products/Release/GoveeHygro.app /Applications/GoveeHygro.app
pkill -f GoveeHygroWidget || true
open /Applications/GoveeHygro.app
/usr/libexec/PlistBuddy -c "Print CFBundleVersion" /Applications/GoveeHygro.app/Contents/PlugIns/GoveeHygroWidget.appex/Contents/Info.plist
