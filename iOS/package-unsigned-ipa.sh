#!/bin/zsh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
IOS_DIR="$ROOT/iOS"
APP_NAME="DesktopPetOrHumanMobile"
VERSION="${VERSION:-$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$IOS_DIR/$APP_NAME/Info.plist")}"
BUILD_NUMBER="${BUILD_NUMBER:-$(/usr/libexec/PlistBuddy -c 'Print CFBundleVersion' "$IOS_DIR/$APP_NAME/Info.plist")}"
BUNDLE_ID="${BUNDLE_ID:-com.huang1988pioneer.desktoppetorhumanmobile}"
BUILD_DIR="$IOS_DIR/build"
APP_BUNDLE="$BUILD_DIR/Payload/$APP_NAME.app"
DIST_DIR="$ROOT/releases/ios/v$VERSION"
OUTPUT_IPA="$DIST_DIR/$APP_NAME-v$VERSION-ios-unsigned.ipa"

rm -rf "$BUILD_DIR/Payload"
mkdir -p "$BUILD_DIR/Payload" "$DIST_DIR"

xcodebuild -quiet build \
  -project "$IOS_DIR/$APP_NAME.xcodeproj" -scheme "$APP_NAME" \
  -configuration Release -destination 'generic/platform=iOS' \
  -derivedDataPath "$BUILD_DIR/DerivedData-unsigned" \
  PRODUCT_BUNDLE_IDENTIFIER="$BUNDLE_ID" CODE_SIGNING_ALLOWED=NO
ditto "$BUILD_DIR/DerivedData-unsigned/Build/Products/Release-iphoneos/$APP_NAME.app" "$APP_BUNDLE"
/usr/bin/plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP_BUNDLE/Info.plist"
/usr/bin/plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$APP_BUNDLE/Info.plist"
test -f "$APP_BUNDLE/Assets.car"
test -f "$APP_BUNDLE/Characters/greenhouse_scene.png"
/usr/libexec/PlistBuddy -c 'Print CFBundleIcons:CFBundlePrimaryIcon:CFBundleIconName' "$APP_BUNDLE/Info.plist"

if [[ -n "${IOS_PROVISIONING_PROFILE_PATH:-}" ]]; then
  cp "$IOS_PROVISIONING_PROFILE_PATH" "$APP_BUNDLE/embedded.mobileprovision"
fi

if [[ -n "${IOS_CODE_SIGN_IDENTITY:-}" ]]; then
  codesign_args=(--force --sign "$IOS_CODE_SIGN_IDENTITY" --timestamp=none)
  if [[ -n "${IOS_ENTITLEMENTS_PATH:-}" ]]; then
    codesign_args+=(--entitlements "$IOS_ENTITLEMENTS_PATH")
  fi
  codesign "${codesign_args[@]}" "$APP_BUNDLE"
else
  echo "No IOS_CODE_SIGN_IDENTITY set; producing ad-hoc signed IPA without provisioning profile."
  codesign --force --sign - --timestamp=none "$APP_BUNDLE"
fi

rm -f "$OUTPUT_IPA"
(
  cd "$BUILD_DIR"
  COPYFILE_DISABLE=1 /usr/bin/zip -qry "$OUTPUT_IPA" Payload
)

shasum -a 256 "$OUTPUT_IPA" | awk '{print $1}' > "$OUTPUT_IPA.sha256"
file "$APP_BUNDLE/$APP_NAME"
/usr/bin/plutil -lint "$APP_BUNDLE/Info.plist"
/usr/bin/unzip -l "$OUTPUT_IPA" | sed -n '1,28p'
echo "$OUTPUT_IPA"
