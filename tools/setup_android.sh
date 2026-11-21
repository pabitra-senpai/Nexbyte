#!/usr/bin/env bash
# Creates the Android project (if missing) and applies Nexbyte's native code,
# manifest, icons and Gradle config. Run once from the project root:
#   bash tools/setup_android.sh
set -euo pipefail
cd "$(dirname "$0")/.."

if [ ! -d android ]; then
  flutter create --org io.nexbyte --project-name nexbyte --platforms android .
fi

# Remove the generated MainActivity (Nexbyte ships its own in io.nexbyte.app)
rm -rf android/app/src/main/kotlin android/app/src/main/java
# Remove Flutter's default widget test (it references a MyApp that does not exist here)
rm -f test/widget_test.dart

cp -R android_overlay/. android/
echo "Android setup done. Next: flutter pub get && flutter run"
