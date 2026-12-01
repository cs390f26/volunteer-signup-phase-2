#!/bin/bash
# Serve the static UI from ui/ on port 8080. The API stays separate (ui/config.js).

cd "$(dirname "$0")/.."
exec python3 -m http.server 8080 --directory ui
