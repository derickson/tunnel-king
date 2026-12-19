# Tunnel King

macOS menu-bar + windowed utility for managing saved SSH tunnels (`ssh -N -L ...`).
Hosts come from `~/.ssh/config`, so your usernames and keys are used automatically.

## Build & run (no Xcode IDE)
    ./scripts/build-app.sh
    open "build/Tunnel King.app"      # or drag it to /Applications

Needs the Swift toolchain (Command Line Tools). The script borrows the SwiftUI macro plugin from
Xcode.app's folder if present; it never opens Xcode.

## Config
`~/Library/Application Support/TunnelKing/config.json` — edit in the GUI or by hand
(window toolbar ▸ Config ▸ Reload). Tunnels use `BatchMode=yes`, so keys must be loadable
without a passphrase prompt (agent / Keychain).
