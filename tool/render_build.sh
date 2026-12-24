#!/usr/bin/env bash
# Builds the web app on Render (see render.yaml).
set -euo pipefail
[ -d flutter ] || git clone https://github.com/flutter/flutter.git -b 3.41.6 --depth 1
./flutter/bin/flutter build web --release --no-wasm-dry-run
