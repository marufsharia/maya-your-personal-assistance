#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/../apps/maya_flutter"
flutter pub get
flutter build windows
