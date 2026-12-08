#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" != Darwin ]]; then
  echo "Quickspace.app must be built on macOS with the Xcode Command Line Tools." >&2
  exit 1
fi

cd "$(dirname "$0")/.."
swift build -c release --product Quickspace
products="$(swift build -c release --show-bin-path)"
resources="Quickspace_QuickspaceCore.bundle"
output="$PWD/dist/Quickspace.app"
staging="$(mktemp -d "$PWD/.build/quickspace-app.XXXXXXXX")"
trap 'rm -rf "$staging"' EXIT

app="$staging/Quickspace.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$(dirname "$output")"
cp packaging/Info.plist "$app/Contents/Info.plist"
cp "$products/Quickspace" "$app/Contents/MacOS/Quickspace"
ditto "$products/$resources" "$app/Contents/Resources/$resources"
plutil -lint "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

if [[ -e "$output" ]]; then
  mv "$output" "$staging/previous.app"
fi
if ! mv "$app" "$output"; then
  if [[ -d "$staging/previous.app" ]]; then
    mv "$staging/previous.app" "$output"
  fi
  exit 1
fi
printf 'Built: %s\n' "$output"
