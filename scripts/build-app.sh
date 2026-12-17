#!/usr/bin/env bash
# Build Ionian Flow.app into build/ and sign it.
# Signs with the "Ionian Flow Dev" identity if present (run scripts/make-cert.sh once) so macOS keeps
# Microphone/Accessibility/Input Monitoring grants across rebuilds; otherwise falls back to ad-hoc.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP="$ROOT/build/Ionian Flow.app"

# Shipped files must not carry this Mac's paths (assert and __FILE__ strings, debug info). Map the checkout
# root, which holds app/.build/checkouts too, to a fixed name for swiftc and for clang (C and C++ targets).
# The resource bundle accessors SwiftPM generates in this toolchain carry no build-path fallback (they look next to
# the app only; `#filePath` literals ignore the map, so the source-tree fallbacks compile in debug builds only; the compiled binary holds none of the .build/.../release/*.bundle paths), so nothing else needs mapping.
MAP="$ROOT=/ionian-flow"
# swift build compiles mlx-swift's .metal files too; without the Metal Toolchain it fails partway with
# unexplained errors. --check names the fix in seconds. When xcode-select points elsewhere (command line tools) it
# falls back to an installed Xcode and reports it as DEVELOPER_DIR=<path>; export that so swift build and the
# rest of this script use the Xcode that was validated. (Plain assignment, so a failing --check aborts under set -e.)
CHECK_OUT="$("$ROOT/scripts/build-metallib.sh" --check)"
echo "$CHECK_OUT"
CHECKED_DEV="$(printf '%s\n' "$CHECK_OUT" | sed -n 's/^DEVELOPER_DIR=//p' | tail -1)"
if [ -n "$CHECKED_DEV" ]; then export DEVELOPER_DIR="$CHECKED_DEV"; fi
swift build -c release --package-path "$ROOT/app" \
  -Xswiftc -file-prefix-map -Xswiftc "$MAP" -Xswiftc -debug-prefix-map -Xswiftc "$MAP" \
  -Xcc -ffile-prefix-map="$MAP" -Xcxx -ffile-prefix-map="$MAP"
# MLX's Metal kernels, compiled from the mlx-swift sources (needs Xcode + Metal Toolchain, see build-metallib.sh).
# Builds the metallib before the bundle is assembled; the preflight above already checked the toolchain, and the
# package is resolved by now.
"$ROOT/scripts/build-metallib.sh"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"
cp "$ROOT/app/.build/release/IonianFlow" "$APP/Contents/MacOS/IonianFlow"
# The linker records the absolute path of every object file (debug-map entries, one per .o) for dsymutil and
# the debugger; no prefix map reaches them. Drop those entries; function symbols stay, so backtraces still name code.
strip -S "$APP/Contents/MacOS/IonianFlow"
# Swift 6.2 back-deployment library: macOS 26 has it in /usr/lib/swift, macOS 15 does not, and the binary would
# otherwise only find it in the Xcode toolchain rpath (absent on a user's Mac). Ship it next to the binary.
if otool -L "$APP/Contents/MacOS/IonianFlow" | grep -q "@rpath/libswiftCompatibilitySpan.dylib"; then
  SPAN="$(dirname "$(xcrun --find swift)")/../lib/swift-6.2/macosx/libswiftCompatibilitySpan.dylib"
  [ -f "$SPAN" ] || SPAN="$(dirname "$(xcrun --find swift)")/../lib/swift/macosx/libswiftCompatibilitySpan.dylib"
  mkdir -p "$APP/Contents/Frameworks"
  cp "$SPAN" "$APP/Contents/Frameworks/libswiftCompatibilitySpan.dylib"
  install_name_tool -add_rpath @executable_path/../Frameworks "$APP/Contents/MacOS/IonianFlow"
fi
# The prebuilt Rust library inside FluidAudio (NemoTextProcessing) carries its CI runner's source paths in panic
# messages; nothing can map them at build time. Rewrite the prefix in place with a string of the same length
# (the strings are only ever printed, never opened), so the binary keeps its layout. Signing below seals the result.
perl -pi -e 's#/Users/runner/#/build/runner/#g' "$APP/Contents/MacOS/IonianFlow"
# Drop rpaths into this Mac's toolchains (Xcode, Metal Toolchain cryptex): they do not exist on a user's Mac.
otool -l "$APP/Contents/MacOS/IonianFlow" | awk '/LC_RPATH/{r=1} r&&/ path /{print $2; r=0}' | while read -r p; do
  case "$p" in /Applications/*|/Library/Developer/*|/var/run/*|/private/var/run/*) install_name_tool -delete_rpath "$p" "$APP/Contents/MacOS/IonianFlow" ;; esac
done
cp "$ROOT/app/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
cp -R "$ROOT/app/Resources/Fonts" "$APP/Contents/Resources/Fonts"
cp -R "$ROOT/app/Resources/Chrome" "$APP/Contents/Resources/Chrome"
cp "$ROOT/app/Resources/ThirdPartyNotices.md" "$APP/Contents/Resources/ThirdPartyNotices.md"
# Resources/, not MacOS/: codesign rejects loose data files next to the binary. ModelStore.activateMetallib points
# MLX.GPU.metallib there.
cp "$ROOT/app/.build/mlx.metallib" "$APP/Contents/Resources/mlx.metallib"
# Word-frequency table for VocabNormalizer (committed data, CC BY-SA 4.0; see ThirdPartyNotices.md).
if [ -f "$ROOT/app/Resources/wordfreq.tsv" ]; then cp "$ROOT/app/Resources/wordfreq.tsv" "$APP/Contents/Resources/wordfreq.tsv"; fi
cp "$ROOT/app/Resources/Info.plist" "$APP/Contents/Info.plist"

# One identity for everything: the Span dylib first (nested code is signed before the code that contains it), then the app.
KC="$HOME/Library/Keychains/ionian-flow-signing.keychain-db"
if [[ -f "$KC" ]] && security find-certificate -c "Ionian Flow Dev" "$KC" >/dev/null 2>&1; then
  security unlock-keychain -p ionian-flow "$KC"
  SIGN=(--keychain "$KC" --sign "Ionian Flow Dev")
  SIGNED="Signed with Ionian Flow Dev"
else
  SIGN=(--sign -)
  SIGNED="Ad-hoc signed (permissions reset on every rebuild; run scripts/make-cert.sh to fix)"
fi
for DYLIB in "$APP"/Contents/Frameworks/*.dylib; do
  [ -e "$DYLIB" ] && codesign --force "${SIGN[@]}" "$DYLIB"
done
codesign --force "${SIGN[@]}" "$APP"
echo "$SIGNED"
codesign --verify --deep --strict "$APP"

# Release gate: no file in the bundle may name the checkout, this Mac's home folder or any /Users/ path (build paths
# leak who built it). $ROOT is checked on its own so a checkout outside /Users/ and $HOME is caught too.
LEAKS="$(cd "$APP" && find . -type f -print0 | xargs -0 grep -laF -e "$ROOT" -e "$HOME" -e "/Users/" || true)"
if [ -n "$LEAKS" ]; then
  echo "error: build-machine paths found in the bundle:" >&2
  echo "$LEAKS" >&2
  exit 1
fi
echo "Built $APP"
