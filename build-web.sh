#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")"
if [ -x .local/flutter/bin/flutter ]; then export PATH="$PWD/.local/flutter/bin:$PATH"; fi
command -v flutter >/dev/null || { echo "Install Flutter on PATH before building."; exit 1; }
# Both web clients use the same local PDF.js version.
pdfjs=frontend/node_modules/pdfjs-dist
[ -f "$pdfjs/build/pdf.min.mjs" ] || npm ci --prefix frontend
(cd flutter_app && flutter build web --release --no-web-resources-cdn --no-wasm-dry-run)
target=flutter_app/build/web/pdfjs
mkdir -p "$target"
cp "$pdfjs"/build/pdf{,.worker}.min.mjs "$pdfjs/LICENSE" "$target/"
cp -R "$pdfjs"/{cmaps,standard_fonts,wasm,iccs} "$target/"
