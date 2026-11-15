#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
flutter create --platforms=android,web --project-name proteksi_dini_kebakaran .
flutter pub get
printf '\nSiap. Jalankan: flutter run\n'
