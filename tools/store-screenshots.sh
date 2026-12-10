#!/bin/bash
# Captures the App Store screenshots (StoreScreenshotTests) on the two required simulators and copies
# them to marketing/screenshots/<device>/NN-name.png. Fails if any PNG is not the exact App Store size.
# Needs full Xcode. Optional: GATE=<script> runs xcodebuild as `$GATE <logfile> xcodebuild ...`.
set -euo pipefail
cd "$(dirname "$0")/.."

# slug|simulator|width|height (portrait). Sizes: developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications
DEVICES=(
  "iphone-6.9|iPhone 18 Pro Max|1320|2868"
  "ipad-13|iPad Pro 13-inch (M5)|2064|2752"
)
OUT=marketing/screenshots
WORK="${TMPDIR:-/tmp}/store-screenshots"
LOGS="${LOG_DIR:-$WORK}"
mkdir -p "$WORK" "$LOGS"
export TEST_RUNNER_STORE_SCREENSHOTS=1
UDIDS=()
cleanup() { for u in ${UDIDS[@]+"${UDIDS[@]}"}; do xcrun simctl status_bar "$u" clear || true; done; }
trap cleanup EXIT

for entry in "${DEVICES[@]}"; do
  IFS='|' read -r slug sim width height <<< "$entry"
  [ -z "${ONLY:-}" ] || [ "$ONLY" = "$slug" ] || continue # ONLY=ipad-13 runs one device
  udid=$(xcrun simctl list devices available | grep -F "    $sim (" | head -1 | sed -E 's/.*\(([0-9A-F-]{36})\).*/\1/')
  [ -n "$udid" ] || { echo "FAIL: no simulator named '$sim'" >&2; exit 1; }
  UDIDS+=("$udid")
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3

  result="$WORK/$slug.xcresult"
  export_dir="$WORK/$slug-export"
  rm -rf "$result" "$export_dir"
  cmd=(xcodebuild -project PureSudoku.xcodeproj -scheme PureSudoku -destination "platform=iOS Simulator,id=$udid"
       -parallel-testing-enabled NO -only-testing:PureSudokuUITests/StoreScreenshotTests -resultBundlePath "$result" test)
  echo "== $slug: running on $sim"
  if [ -n "${GATE:-}" ]; then
    "$GATE" "$LOGS/shots-$slug.log" "${cmd[@]}" > /dev/null || { echo "FAIL: tests failed on $sim, see $LOGS/shots-$slug.log" >&2; exit 1; }
  else
    "${cmd[@]}" > "$LOGS/shots-$slug.log" 2>&1 || { echo "FAIL: tests failed on $sim, see $LOGS/shots-$slug.log" >&2; exit 1; }
  fi

  xcrun xcresulttool export attachments --path "$result" --output-path "$export_dir" > /dev/null
  rm -rf "${OUT:?}/$slug"
  mkdir -p "$OUT/$slug"
  # manifest.json lists each attachment's file and the name the test gave it (01-game-light_0_<uuid>.png).
  count=0
  while IFS=$'\t' read -r file name; do
    base=$(sed -E 's/_[0-9]+_[0-9A-Fa-f-]{36}\.[a-z]+$//; s/\.png$//' <<< "$name")
    [[ "$base" =~ ^[0-9]{2}- ]] || continue
    w=$(sips -g pixelWidth "$export_dir/$file" | awk '/pixelWidth/{print $2}')
    h=$(sips -g pixelHeight "$export_dir/$file" | awk '/pixelHeight/{print $2}')
    [ "$w" = "$width" ] && [ "$h" = "$height" ] || { echo "FAIL: $slug/$base.png is ${w}x${h}, need ${width}x${height}" >&2; exit 1; }
    cp "$export_dir/$file" "$OUT/$slug/$base.png"
    count=$((count + 1))
  done < <(python3 -I -c '
import json, sys
for test in json.load(open(sys.argv[1])):
    for a in test["attachments"]:
        print(a["exportedFileName"], a["suggestedHumanReadableName"], sep="\t")
' "$export_dir/manifest.json")
  [ "$count" -ge 6 ] || { echo "FAIL: only $count screenshots for $slug" >&2; exit 1; }
  echo "== $slug: $count screenshots, all ${width}x${height}"
done
