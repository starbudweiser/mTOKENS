#!/bin/zsh
# Publie une version : compile, notarise (Apple), zippe puis crée la release GitHub avec son .sha256.
# La version vient de Resources/Info.plist, les notes de DEV/_TOOLS/changelogs/mTOKENS_<version>.txt.
set -euo pipefail
cd "$(dirname "$0")"
TOOLS="/Volumes/OWC 6To/TAF/DEV/_TOOLS"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
TAG="v$VERSION"
DIST="$PWD/dist"
git diff --quiet && git diff --cached --quiet || { echo "Modifications non commitées : commiter avant la release." >&2; exit 1; }
! git rev-parse "$TAG" >/dev/null 2>&1 || { echo "La version $TAG existe déjà." >&2; exit 1; }

NO_INSTALL=1 ./build_app.sh
DIST="$DIST" "$TOOLS/notarize_app.sh" mTOKENS.app
(cd "$DIST" && shasum -a 256 mTOKENS.zip > mTOKENS.zip.sha256)
python3 "$TOOLS/release_notes.py" mTOKENS "$VERSION" --sha "$DIST/mTOKENS.zip.sha256" -o "$DIST/notes.md"

git tag "$TAG" && git push -q origin "$TAG"
gh release create "$TAG" "$DIST/mTOKENS.zip" "$DIST/mTOKENS.zip.sha256" --title "mTOKENS $VERSION" --notes-file "$DIST/notes.md"
