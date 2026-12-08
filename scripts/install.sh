#!/usr/bin/env bash
# Builds Glance, installs it to /Applications and launches it.
set -euo pipefail
cd "$(dirname "$0")/.."

./scripts/build-app.sh
pkill -x Glance 2>/dev/null || true
rm -rf /Applications/Glance.app
cp -R build/Glance.app /Applications/
open /Applications/Glance.app
echo "Installed /Applications/Glance.app"
