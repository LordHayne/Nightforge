#!/bin/bash
# Builds both probes as small background apps (no Dock icon) and runs them.
#   run.sh power        – Apple Event permission + sleep rights, prints and exits (sends nothing)
#   run.sh home [sek]   – listens to the Home button for [sek] seconds (default 300)
# Output: $OUT (default ./result-<probe>.txt). Needs the Command Line Tools with the macOS 27 SDK.
set -euo pipefail
cd "$(dirname "$0")"
WHICH="${1:-power}"; SECS="${2:-300}"
WORK="${WORK:-$(mktemp -d)}"
SDK="$(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX27*.sdk 2>/dev/null | tail -1)"
[ -n "$SDK" ] || { echo "macOS 27 SDK fehlt" >&2; exit 1; }
NAME=$([ "$WHICH" = home ] && echo HomeProbe || echo PowerProbe)
APP="$WORK/$NAME.app"; mkdir -p "$APP/Contents/MacOS"
swiftc -sdk "$SDK" -o "$APP/Contents/MacOS/$NAME" "$WHICH-probe.swift"
cat > "$APP/Contents/Info.plist" <<PL
<?xml version="1.0" encoding="UTF-8"?><!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd"><plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.lordhayne.nightforge.$WHICH-probe</string><key>CFBundleExecutable</key><string>$NAME</string>
<key>CFBundlePackageType</key><string>APPL</string><key>LSUIElement</key><true/></dict></plist>
PL
codesign -s - -f "$APP" 2>/dev/null
OUT="${OUT:-$PWD/result-$WHICH.txt}"
if [ "$WHICH" = home ]; then open -n -W "$APP" --args "$SECS" "$OUT"; else open -n -W "$APP" --args "$OUT"; fi
cat "$OUT"
