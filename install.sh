#!/bin/bash
# Builds Huefold from source and installs it into /Applications.
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v swift >/dev/null; then
    echo "Install Apple's Command Line Tools first:  xcode-select --install"
    exit 1
fi

./scripts/build_app.sh
osascript -e 'quit app "Huefold"' >/dev/null 2>&1 || true
rm -rf /Applications/Huefold.app
ditto dist/Huefold.app /Applications/Huefold.app
open /Applications/Huefold.app
/System/Library/CoreServices/pbs -update || true
echo "Huefold is installed and running."
