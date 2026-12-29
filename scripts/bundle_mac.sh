#!/usr/bin/env bash
# Builds dist/Blood Draw.app: a release binary, the compiled icon and a signature. Needs Xcode 26 or later.
#
# The app is signed with the first "Apple Development" certificate on this Mac, or ad hoc without one.
# SIGN="Developer ID Application" requires another certificate, as scripts/release.sh does.
#
# OUT_APP=PATH puts the app at PATH instead, in a folder on the same disk as dist/, and leaves dist/ alone.
set -euo pipefail
cd "$(dirname "$0")/.."

BLOOD="$(command -v blood || echo "$HOME/.blood/bin/blood")"
[ -x "$BLOOD" ] || { echo "error: blood not found; install it or put it on PATH" >&2; exit 1; }

identity="$(security find-identity -v -p codesigning |
    awk -v name="\"${SIGN:-Apple Development}" 'index($0, name) && !found { print $2; found = 1 }')"
stamp=--timestamp=none
if [ -n "${SIGN:-}" ]; then
    [ -n "$identity" ] || { echo "error: no certificate \"$SIGN\" on this Mac" >&2; exit 1; }
    stamp=--timestamp
fi

APP="${OUT_APP:-dist/Blood Draw.app}"
mkdir -p build dist

# Each run works in directories of its own, so that two at once cannot mix, and removes only those.
# The app is staged in dist/, because only on the same disk can it trade places with the old one.
BUILD_TMP=
STAGE_DIR=
cleanup() {
    [ -z "$BUILD_TMP" ] || rm -rf "$BUILD_TMP"
    [ -z "$STAGE_DIR" ] || rm -rf "$STAGE_DIR"
}
trap cleanup EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
BUILD_TMP="$(mktemp -d "$PWD/build/.bundle.XXXXXX")"
STAGE_DIR="$(mktemp -d "$PWD/dist/.staging.XXXXXX")"

# Built and checked beside the app, so that a failure leaves the last good one alone.
STAGED="$STAGE_DIR/Blood Draw.app"
RESOURCES="$STAGED/Contents/Resources"
mkdir -p "$STAGED/Contents/MacOS" "$RESOURCES/Licenses"

echo "==> Building"
# Blood drops a build when another of the same source starts, so runs take turns here. The lock goes with
# the process that holds it; only its empty file stays.
lockf -k build/.bundle.lock "$BLOOD" build blood_draw.main --release -o "$STAGED/Contents/MacOS/Blood Draw"

echo "==> Compiling the icon"
# Assets.car is the layered icon of macOS 26 and later, BloodDraw.icns the flat one for everything else.
# Full paths, because actool leaves a helper running that takes others from the folder it was first started in.
xcrun actool "$PWD/mac/BloodDraw.icon" --compile "$RESOURCES" --app-icon BloodDraw --platform macosx \
    --minimum-deployment-target 15.0 --output-partial-info-plist "$BUILD_TMP/icon.plist" \
    --errors --warnings >"$BUILD_TMP/icon.log" || { cat "$BUILD_TMP/icon.log" >&2; exit 1; }
for made in Assets.car BloodDraw.icns; do
    [ -s "$RESOURCES/$made" ] || { cat "$BUILD_TMP/icon.log" >&2; echo "error: actool made no $made" >&2; exit 1; }
done

echo "==> Assembling"
cp mac/Info.plist "$STAGED/Contents/Info.plist"
plutil -lint "$STAGED/Contents/Info.plist"
# What ends up inside the app wants its licenses to go along.
[ ! -f LICENSE ] || cp LICENSE "$RESOURCES/Licenses/Blood Draw.txt"
cp assets/fonts/*-OFL.txt "$RESOURCES/Licenses/"
TOOLCHAIN="$(dirname "$(realpath "$BLOOD")")"
cp "$TOOLCHAIN/LICENSE" "$RESOURCES/Licenses/Blood.txt"
cp "$TOOLCHAIN/THIRD-PARTY-NOTICES.md" "$TOOLCHAIN/UNICODE-LICENSE.txt" "$RESOURCES/Licenses/"

if [ -n "$identity" ]; then echo "==> Signing (${SIGN:-Apple Development})"; else echo "==> Signing (ad hoc)"; fi
codesign --force --options runtime "$stamp" --entitlements mac/BloodDraw.entitlements --sign "${identity:--}" "$STAGED"
codesign --verify --deep --strict "$STAGED"

echo "==> Replacing $APP"
# The old one, if any, ends up in $STAGE_DIR.
lockf -k build/.bundle.lock swift scripts/replace.swift "$STAGED" "$APP"
codesign --verify --deep --strict "$APP"
echo "OK: $APP"
