#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$ROOT_DIR"

SOURCE="${1:-apps/maya_core/target/release/maya_core.dll}"
TARGETS=(
  "apps/maya_flutter/assets/native/maya_core.dll"
  "apps/maya_flutter/windows/runner/Release/maya_core.dll"
  "apps/maya_flutter/build/windows/x64/runner/Debug/data/flutter_assets/assets/native/maya_core.dll"
  "apps/maya_flutter/build/windows/x64/runner/Release/data/flutter_assets/assets/native/maya_core.dll"
  "build/windows/x64/runner/Debug/data/flutter_assets/assets/native/maya_core.dll"
  "build/windows/x64/runner/Release/data/flutter_assets/assets/native/maya_core.dll"
)

if [ ! -f "$SOURCE" ]; then
  echo "Source DLL not found: $SOURCE" >&2
  exit 1
fi

for t in "${TARGETS[@]}"; do
  mkdir -p "$(dirname "$t")"
  cp "$SOURCE" "$t"
  echo "Copied $SOURCE -> $t"
done
