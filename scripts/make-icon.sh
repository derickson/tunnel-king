#!/bin/zsh
# Regenerates scripts/AppIcon.icns from scripts/make-icon.swift.
set -euo pipefail
cd "$(dirname "$0")/.."
rm -rf build/AppIcon.iconset
swift scripts/make-icon.swift
iconutil -c icns build/AppIcon.iconset -o scripts/AppIcon.icns
echo "Wrote scripts/AppIcon.icns (run ./scripts/build-app.sh to bundle it)"
