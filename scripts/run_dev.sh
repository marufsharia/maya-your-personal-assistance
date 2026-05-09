#!/usr/bin/env bash
set -euo pipefail

ROOT="$(dirname "$0")/.."

(
  cd "$ROOT/backend/maya_ai_service"
  uvicorn app.main:app --reload --host 127.0.0.1 --port 8000
) &

(
  cd "$ROOT/apps/maya_flutter"
  flutter run -d windows
)
