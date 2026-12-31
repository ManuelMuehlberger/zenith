#!/usr/bin/env bash

set -euo pipefail

echo "Validating prebuilt CI image toolchain"
java -version
flutter --version
dart --version
flutter doctor -v

flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-fatal-infos
flutter test \
  test/domain/calculations_strength_test.dart \
  test/domain/insights_test.dart \
  test/services/sync/crypt_test.dart \
  test/ui/cover/cover_painting_test.dart
flutter build apk --release
