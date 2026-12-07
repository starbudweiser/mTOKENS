#!/bin/zsh
# Construit et signe mTOKENS.app puis l'installe. DEV=1 : « mTOKENS Dev.app », laissée ici. NO_INSTALL=1 : ne pas installer.
set -euo pipefail
cd "$(dirname "$0")"
APP="mTOKENS.app"
if [ -n "${DEV:-}" ]; then APP="mTOKENS Dev.app"; NO_INSTALL=1; fi
DEST="${INSTALL_DIR:-$HOME/Applications/Applications Personnelles}"
rm -rf "./${APP:?}"; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 -parse-as-library -target arm64-apple-macos14 -o "$APP/Contents/MacOS/mTOKENS" Sources/*.swift Sources/shared/*.swift
cp Resources/fonts/* "$APP/Contents/Resources/"
cp Resources/Info.plist "$APP/Contents/Info.plist"
if [ -f assets/AppIcon.icns ]; then
  cp assets/AppIcon.icns "$APP/Contents/Resources/"
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi
if [ -n "${DEV:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.starbudweiser.mTOKENS.dev" -c "Set :CFBundleName mTOKENS Dev" "$APP/Contents/Info.plist"
fi
"/Volumes/OWC 6To/TAF/DEV/_TOOLS/sign_app.sh" "$APP"
if [ -z "${NO_INSTALL:-}" ]; then
  mkdir -p "$DEST"; pkill -x mTOKENS 2>/dev/null || true
  rm -rf "${DEST:?}/${APP:?}"; cp -R "$APP" "$DEST/$APP"; echo "Installée : $DEST/$APP"
fi
echo "OK : $APP"
