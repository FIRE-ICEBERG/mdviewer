#!/usr/bin/env bash
# Captures raw store screenshots for every device and locale into
# build/screenshots/raw/<device>/<locale>_<scene>.png.
# Usage: tool/store_screenshots/capture.sh [device ...]   (iphone ipad android macos)
set -euo pipefail
cd "$(dirname "$0")/../.."

avd=Medium_Phone_API_36.1

device_id() {
  case $1 in
    android)
      local id
      id=$(adb devices | awk '/^emulator-/{print $1; exit}')
      if [[ -z $id ]]; then
        "$ANDROID_HOME/emulator/emulator" -avd "$avd" -no-snapshot-save >/dev/null 2>&1 &
        adb wait-for-device
        until [[ $(adb shell getprop sys.boot_completed | tr -d '\r') == 1 ]]; do sleep 2; done
        id=$(adb devices | awk '/^emulator-/{print $1; exit}')
      fi
      # Clean status bar.
      adb -s "$id" shell settings put global sysui_demo_allowed 1
      adb -s "$id" shell am broadcast -a com.android.systemui.demo -e command enter >/dev/null
      adb -s "$id" shell am broadcast -a com.android.systemui.demo -e command clock -e hhmm 0941 >/dev/null
      echo "$id" ;;
    iphone | ipad)
      local name id
      [[ $1 == iphone ]] && name="iPhone 18 Pro Max" || name="iPad Pro 13-inch (M5)"
      id=$(xcrun simctl list devices available | grep -F "$name (" | head -1 | grep -oE '[0-9A-F-]{36}')
      xcrun simctl boot "$id" 2>/dev/null || true
      xcrun simctl bootstatus "$id" -b >/dev/null
      xcrun simctl status_bar "$id" override --time 9:41 --batteryState charged \
        --batteryLevel 100 --cellularBars 4 --wifiBars 3
      echo "$id" ;;
    macos) echo macos ;;
    *) echo "unknown device: $1" >&2; exit 1 ;;
  esac
}

ANDROID_HOME=${ANDROID_HOME:-$HOME/Library/Android/sdk}
[[ $# -gt 0 ]] || set -- iphone ipad android
for d in "$@"; do
  id=$(device_id "$d")
  for locale in en ko; do
    echo "== $d $locale"
    SHOT_DIR="build/screenshots/raw/$d" flutter drive \
      --driver test_driver/integration_test.dart \
      --target integration_test/screenshots_test.dart \
      -d "$id" --dart-define=LOCALE="$locale"
  done
done
