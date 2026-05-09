#!/usr/bin/env bash
set -euo pipefail

SKIP_RUST=${1:-}
SKIP_FLUTTER=${2:-}
SKIP_PYTHON=${3:-}

echo "Starting full build: Rust + Flutter + Python"

if [ "$SKIP_RUST" != "--skip-rust" ]; then
  echo "Building Rust native library..."
  (cd apps/maya_core && cargo build --release)
  echo "Copying maya_core.dll into Flutter outputs..."
  ./scripts/copy_maya_core_to_flutter_windows.sh
fi

if [ "$SKIP_FLUTTER" != "--skip-flutter" ]; then
  echo "Building Flutter Windows app..."
  (cd apps/maya_flutter && flutter pub get && flutter build windows)
fi

if [ "$SKIP_PYTHON" != "--skip-python" ]; then
  echo "Installing Python dependencies into .venv if present..."
  if [ -f .venv/bin/activate ]; then
    source .venv/bin/activate
  elif [ -f .venv/Scripts/activate ]; then
    # On Windows bash
    source .venv/Scripts/activate
  else
    echo "No .venv found at workspace root; skipping activation"
  fi

  SERVICES=(
    backend/maya_ai_service
    backend/maya_sync_service
    backend/maya_voice_service
  )

  for s in "${SERVICES[@]}"; do
    req="$s/requirements.txt"
    if [ -f "$req" ]; then
      echo "Installing $req"
      pip install -r "$req"
    else
      echo "No requirements.txt for $s; skipping"
    fi
  done
fi

echo "Build complete."
