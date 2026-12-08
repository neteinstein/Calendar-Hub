#!/usr/bin/env bash
# Builds "Calendar Hub.app" into ./build.
#
#   scripts/build-app.sh                       # ad-hoc signed, for your own Mac
#   SIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" scripts/build-app.sh
#                                              # signed for sharing (then notarize, see README)
#
# Any arguments are passed on to `swift build`. The Homebrew formula passes --disable-sandbox,
# since SwiftPM can't sandbox its manifest build inside Homebrew's own build sandbox.
set -euo pipefail

cd "$(dirname "$0")/.."
APP="build/Calendar Hub.app"
IDENTITY="${SIGN_IDENTITY:--}"

# With the macOS 27 SDK, SwiftUI's @State is a macro, expanded by a compiler plugin
# (SwiftUIMacros) that comes with Xcode but not with the Command Line Tools: with just those,
# every @State in the app fails to build. So when the selected developer tools (xcode-select, or
# DEVELOPER_DIR) lack the plugin, build with an installed Xcode instead, or say what to do.
# swift build takes the SDK of the selected tools whatever SDKROOT says, and Homebrew sets
# SDKROOT (and has its xcrun shim answer for Xcode when the formula needs Xcode), so ask
# /usr/bin/xcrun for that SDK. Xcode keeps the plugin in the SDK's platform folder, where the
# compiler looks for it, as it does in the toolchain.
SELECTED_SDK="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
if grep -qs '"StateMacro"' "$SELECTED_SDK"/System/Library/Frameworks/SwiftUICore.framework/Modules/SwiftUICore.swiftmodule/*.swiftinterface \
  && [[ ! -e "$SELECTED_SDK/../../usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]] \
  && [[ ! -e "$(dirname "$(dirname "$(/usr/bin/xcrun --find swiftc)")")/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]]; then
  XCODE=""
  while IFS= read -r CANDIDATE; do
    if [[ -e "$CANDIDATE/Contents/Developer/Platforms/MacOSX.platform/Developer/usr/lib/swift/host/plugins/libSwiftUIMacros.dylib" ]]; then
      XCODE="$CANDIDATE"
      break
    fi
  done < <(echo /Applications/Xcode.app; mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" 2>/dev/null || true)
  if [[ -n "$XCODE" ]]; then
    echo "note: building with $XCODE: the selected Command Line Tools can't expand SwiftUI's @State" >&2
    export DEVELOPER_DIR="$XCODE/Contents/Developer"
  else
    # Before giving up, a one-view test build, in case the compiler finds the plugin elsewhere.
    PROBE="$(mktemp -d -t calendarhub-probe)"
    printf 'import SwiftUI\nstruct Probe: View {\n  @State private var on = false\n  var body: some View { Toggle("", isOn: $on) }\n}\n' > "$PROBE/Probe.swift"
    PROBE_OUTPUT="$(/usr/bin/xcrun swiftc -typecheck -sdk "$SELECTED_SDK" -module-cache-path "$PROBE/cache" "$PROBE/Probe.swift" 2>&1 || true)"
    rm -rf "$PROBE"
    if [[ "$PROBE_OUTPUT" == *SwiftUIMacros* ]]; then
      cat >&2 <<'EOF'
error: building Calendar Hub with the macOS 27 SDK needs Xcode, not just the Command Line Tools.
SwiftUI's @State is a macro in that SDK, and the compiler plugin that expands it (SwiftUIMacros)
comes with Xcode only. Install Xcode from the App Store and build again: this script finds it
even if xcode-select still points at the Command Line Tools. Or download the app, which needs
neither: https://github.com/neteinstein/Calendar-Hub/releases/latest/download/Calendar-Hub.dmg
EOF
      exit 1
    fi
  fi
fi

# UNIVERSAL=1 builds for Apple silicon and Intel (needs full Xcode, not just the command line tools).
ARCH_FLAGS=()
if [[ "${UNIVERSAL:-0}" == "1" ]]; then ARCH_FLAGS=(--arch arm64 --arch x86_64); fi

# Shortcuts finds the app's actions (App Intents) through metadata that Xcode's
# appintentsmetadataprocessor makes from the compiler's constant values. Without full Xcode
# (just the command line tools) it's skipped: the app works the same, its actions just aren't
# in Shortcuts. Its calendarhub:// links work either way.
INTENTS_FLAGS=()
PROCESSOR="$(xcrun --find appintentsmetadataprocessor 2>/dev/null || true)"
if [[ -n "$PROCESSOR" ]]; then
  PROTOCOLS="$(mktemp -t calendarhub-protocols)"
  echo '["AppIntent","EntityQuery","AppEntity","TransientEntity","AppEnum","AppShortcutProviding","AppShortcutsProvider","AnyResolverProviding","AppIntentsPackage","DynamicOptionsProvider"]' > "$PROTOCOLS"
  INTENTS_FLAGS=(-Xswiftc -emit-const-values -Xswiftc -Xfrontend -Xswiftc -const-gather-protocols-file
                 -Xswiftc -Xfrontend -Xswiftc "$PROTOCOLS")
fi

swift build -c release --product CalendarHub ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} ${INTENTS_FLAGS[@]+"${INTENTS_FLAGS[@]}"} "$@"
BIN="$(swift build -c release --product CalendarHub ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} ${INTENTS_FLAGS[@]+"${INTENTS_FLAGS[@]}"} "$@" --show-bin-path)/CalendarHub"
# The desktop widget, an app extension in the app's PlugIns folder.
swift build -c release --product CalendarHubWidget ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} "$@"
WIDGET_BIN="$(dirname "$BIN")/CalendarHubWidget"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/CalendarHub"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

if [[ -n "$PROCESSOR" ]]; then
  # SwiftPM's own build system names the file after the module; Swift Build (SwiftPM's build
  # system in newer toolchains) adds "-primary". Only the CalendarHub module's, not
  # CalendarHubCore-primary's or CalendarHubWidget-primary's. The newest, in case .build still
  # has one from the other build system.
  CONST_VALUES="$(find .build \( -name 'CalendarHub.swiftconstvalues' -o -name 'CalendarHub-primary.swiftconstvalues' \) \
                    -newer Package.swift -exec ls -t {} + 2>/dev/null | head -n 1)"
  if [[ -n "$CONST_VALUES" ]]; then
    WORK="$(mktemp -d -t calendarhub-intents)"
    find "$PWD/Sources/CalendarHub" -name '*.swift' > "$WORK/sources.txt"
    echo "$PWD/$CONST_VALUES" > "$WORK/constvalues.txt"
    XCODE_BUILD="$(xcodebuild -version 2>/dev/null | awk '/Build version/ { print $3 }')"
    "$PROCESSOR" \
      --toolchain-dir "$(dirname "$(dirname "$(dirname "$PROCESSOR")")")" \
      --module-name CalendarHub \
      --sdk-root "$(xcrun --show-sdk-path)" \
      --xcode-version "${XCODE_BUILD:-16F6}" \
      --platform-family macOS \
      --deployment-target 14.0 \
      --target-triple "$(uname -m)-apple-macos14.0" \
      --source-file-list "$WORK/sources.txt" \
      --swift-const-vals-list "$WORK/constvalues.txt" \
      --output "$APP/Contents/Resources" \
      --force --no-app-shortcuts-localization \
      || echo "warning: couldn't make the Shortcuts metadata; the app's actions won't be in Shortcuts" >&2
    rm -rf "$WORK"
  else
    echo "warning: no constant values for the Shortcuts metadata; the app's actions won't be in Shortcuts" >&2
  fi
fi

WIDGET="$APP/Contents/PlugIns/CalendarHubWidget.appex"
mkdir -p "$WIDGET/Contents/MacOS"
cp "$WIDGET_BIN" "$WIDGET/Contents/MacOS/CalendarHubWidget"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Support/Info.plist)"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' Support/Info.plist)"
sed -e "s/VERSION/$VERSION/" -e "s/BUILD/$BUILD/" Support/Widget-Info.plist > "$WIDGET/Contents/Info.plist"

# The widget first: signing the app seals what's inside it.
if [[ "$IDENTITY" == "-" ]]; then
  codesign --force --sign - --entitlements Support/Widget.entitlements "$WIDGET"
  codesign --force --sign - "$APP"
else
  codesign --force --options runtime --timestamp \
    --entitlements Support/Widget.entitlements \
    --sign "$IDENTITY" "$WIDGET"
  codesign --force --options runtime --timestamp \
    --entitlements Support/CalendarHub.entitlements \
    --sign "$IDENTITY" "$APP"
fi

echo "Built $APP"
