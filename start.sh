#!/usr/bin/env bash
# Local macOS/Linux launcher after the one-time install in README.md.
set -eu
cd "$(dirname "$0")"
for port in 4000 8000 5173; do
  if curl --max-time 2 -s "http://localhost:$port/" >/dev/null; then
    echo "Local port $port is already in use. Check whether PDFMind is running."
    exit 1
  fi
done
if [ "${PDFMIND_UI:-flutter}" = flutter ]; then
  web=flutter_app/build/web
  if [ ! -f "$web/pdfjs/pdf.worker.min.mjs" ] || [ ! -f "$web/main.dart.js" ] ||
     [ build-web.sh -nt "$web/main.dart.js" ] || [ flutter_app/pubspec.yaml -nt "$web/main.dart.js" ] ||
     [ -n "$(find flutter_app/lib flutter_app/assets flutter_app/web -type f -newer "$web/main.dart.js" -print -quit)" ]; then
    ./build-web.sh
  fi
  ui=(preview --outDir ../flutter_app/build/web --port 5173 --strictPort)
elif [ "$PDFMIND_UI" = react ]; then
  ui=(--port 5173 --strictPort)
else
  echo 'Set PDFMIND_UI to flutter or react.'
  exit 1
fi
node setup.mjs
# Validate configuration before starting the models or Docker containers.
database=$(cd backend && node --input-type=module -e '
  import { client } from "./src/db.js";
  const hosts = client.options.hosts;
  const local = hosts?.length === 1 && hosts[0].port === 27018 &&
    ["127.0.0.1", "localhost"].includes(hosts[0].host);
  console.log(local ? "local" : "external");
')
vectors=$(cd ai && .venv/bin/python qdrant_store.py)
if [ "$database" = local ]; then docker compose --profile local-db up -d mongo; fi
if [ "$vectors" = local ]; then docker compose --profile local-vectors up -d qdrant; fi
pids=()
cleanup() {
  for pid in "${pids[@]-}"; do kill "$pid" 2>/dev/null || true; done
}
trap cleanup EXIT
trap 'exit 130' INT TERM
if grep -q '^LLM_PROVIDER=ollama' ai/.env && ! curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1; then
  command -v ollama >/dev/null || { echo 'Install Ollama or configure OpenAI in ai/.env'; exit 1; }
  ollama serve &
  pids+=("$!")
fi
(cd ai && exec .venv/bin/uvicorn main:app --port 8000) &
ai_pid=$!
pids+=("$ai_pid")
# FastAPI loads MiniLM before accepting requests.
until curl -fsS http://127.0.0.1:8000/openapi.json >/dev/null 2>&1; do
  kill -0 "$ai_pid" 2>/dev/null || exit 1
  sleep 1
done
(cd backend && exec node src/server.js) &
api_pid=$!
pids+=("$api_pid")
until curl -s http://127.0.0.1:4000/api/auth/me >/dev/null; do
  kill -0 "$api_pid" 2>/dev/null || exit 1
  sleep 1
done
(cd frontend && exec node node_modules/vite/bin/vite.js "${ui[@]}") &
web_pid=$!
pids+=("$web_pid")
wait "$web_pid"
