#!/usr/bin/env bash
# Render every top-level screen of the app in the iOS Simulator, in light and dark.
# Usage: scripts/screenshots.sh <path/to/Assay.app> <out-dir>
set -euo pipefail
APP="$1"; OUT="$2"
BUNDLE=com.joesupportwiz.assay
mkdir -p "$OUT"

RUNTIME=$(xcrun simctl list runtimes -j | python3 -c 'import json,sys; r=[x for x in json.load(sys.stdin)["runtimes"] if x["platform"]=="iOS" and x["isAvailable"]]; print(r[-1]["identifier"])')
TYPE=$(xcrun simctl list devicetypes -j | python3 -c 'import json,sys; t=[x["identifier"] for x in json.load(sys.stdin)["devicetypes"] if "iPhone" in x["name"] and "Pro" in x["name"] and "Max" not in x["name"]]; print(t[-1])')
echo "Runtime $RUNTIME · device $TYPE"
UDID=$(xcrun simctl create AssayShots "$TYPE" "$RUNTIME")
trap 'xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; xcrun simctl delete "$UDID" >/dev/null 2>&1 || true' EXIT
xcrun simctl boot "$UDID"
xcrun simctl bootstatus "$UDID" -b
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
for attempt in 1 2 3 4; do
  if xcrun simctl install "$UDID" "$APP"; then break; fi
  echo "install attempt $attempt failed; rebooting simulator"
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; sleep 8
  xcrun simctl boot "$UDID"; xcrun simctl bootstatus "$UDID" -b; sleep 5
  [ "$attempt" = 4 ] && { echo "install failed 4 times"; exit 1; }
done

shot() { # name, appearance, args...
  local name="$1" look="$2"; shift 2
  xcrun simctl ui "$UDID" appearance "$look"
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null
  sleep 4
  xcrun simctl io "$UDID" screenshot "$OUT/$name.png" >/dev/null
  echo "  ✓ $name"
}

for look in light dark; do
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "device-workflows" ]]; then
    shot "38-workbench-home-$look" "$look" -uiIPhone -tab home
    shot "39-workbench-studio-$look" "$look" -uiIPhone -tab studio
    shot "40-receipt-calendar-$look" "$look" -uiDemo -route history
    shot "35-display-preset-$look" "$look" -uiIPhone -route display-preset
    shot "36-usb-handoff-$look" "$look" -uiIPhone -route usb-backup
    shot "37-clock-check-$look" "$look" -uiIPhone -route display-check
    continue
  fi
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "brand-audit" ]]; then
    shot "00-onboarding-$look" "$look" -onboarding
    shot "01-home-$look" "$look" -uiDemo -tab home
    shot "07-studio-$look" "$look" -uiDemo -tab studio
    shot "02-lab-$look" "$look" -uiDemo -tab lab
    shot "29-layout-$look" "$look" -uiDemo -route layout-planner -layoutSample
    shot "30-scene-transfer-$look" "$look" -uiDemo -route scene-transfer
    shot "34-bench-$look" "$look" -uiDemo -route bench
    shot "31-crash-review-$look" "$look" -uiDemo -route crash-review
    continue
  fi
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "all" || "${ASSAY_CAPTURE_SET:-all}" == "acceptance" ]]; then
    shot "25-preset-files-$look" "$look" -uiDemo -route preset-files
    shot "26-privacy-lock-$look" "$look" -uiDemo -route privacy-lock
    shot "28-build-library-$look" "$look" -uiDemo -route build-library
    shot "27-supporter-$look" "$look" -uiDemo -route supporter
  fi
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "acceptance" ]]; then continue; fi
  if [[ "${ASSAY_CAPTURE_SET:-all}" != "four-utilities" ]]; then
    shot "23-canvas-$look" "$look" -uiDemo -route canvas -canvasSample
    shot "24-cards-$look" "$look" -uiDemo -route cards
  fi
  shot "22-apple-team-$look" "$look" -uiDemo -route apple-team
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "studio" ]]; then continue; fi
  shot "18-clock-evidence-$look" "$look" -route display-check -uiDemo
  shot "19-file-vault-$look" "$look" -route file-vault -uiDemo
  shot "20-scenes-library-$look" "$look" -tab scenes -uiDemo
  shot "21-signer-preflight-$look" "$look" -route signer-preflight -uiDemo
  if [[ "${ASSAY_CAPTURE_SET:-all}" == "four-utilities" ]]; then continue; fi
  shot "00-onboarding-$look"  "$look" -onboarding
  shot "01-home-$look"        "$look" -uiDemo -tab home
  shot "02-lab-$look"         "$look" -uiDemo -tab lab
  shot "03-diagnose-$look"    "$look" -uiDemo -route diagnose
  shot "04-symptom-$look"     "$look" -uiDemo -route symptom:clock-941
  shot "05-fix-review-$look"  "$look" -uiDemo -route fix:clock-941
  shot "06-history-$look"     "$look" -uiDemo -route history
  shot "07-studio-$look"      "$look" -uiDemo -tab studio
  shot "08-more-$look"        "$look" -uiDemo -tab more
  shot "09-gild-$look"        "$look" -uiDemo -route gild
  shot "10-tweak-$look"       "$look" -uiDemo -route tweak:SBShowStatusBarOverridesForRecording
  shot "11-staged-$look"      "$look" -uiDemo -route gild-staged
  shot "12-bluetooth-$look"   "$look" -uiDemo -route bluetooth
  shot "13-network-$look"     "$look" -uiDemo -route network
  shot "14-signet-$look"      "$look" -uiDemo -route signet
  shot "15-alchemy-$look"     "$look" -uiDemo -route alchemy
  shot "16-minis-$look"       "$look" -uiDemo -route minis-report
  shot "17-minis-review-$look" "$look" -uiDemo -route minis-report -minisReportPreview
done
if [[ "${ASSAY_CAPTURE_SET:-all}" == "all" ]]; then
shot "01-home-millennium" light -uiDemo -tab home -theme millennium
shot "01-home-pinstripe"  light -uiDemo -tab home -theme pinstripe
shot "01-home-wallpaper"  dark  -uiDemo -tab home -theme wallpaper
shot "09-gild-millennium" light -uiDemo -route gild -theme millennium
shot "09-gild-pinstripe"  light -uiDemo -route gild -theme pinstripe
shot "09-gild-wallpaper"  dark  -uiDemo -route gild -theme wallpaper
# States that only appear after something has happened, and the lower half of long pages.
for look in light dark; do
  shot "41-home-checked-$look" "$look" -uiDemo -tab home -state checked
  shot "42-lab-checked-$look"  "$look" -uiDemo -tab lab -state checked
  shot "43-fix-result-$look"   "$look" -uiDemo -route fix:clock-941 -state fix-result
  shot "44-receipt-$look"      "$look" -uiDemo -route receipt:213
done
shot "41-home-lower"      light -uiDemo -tab home -state checked -scroll 1
shot "42-lab-lower"       light -uiDemo -tab lab -state checked -scroll 1
shot "43-fix-running"     light -uiDemo -route fix:clock-941 -state fix-running
shot "43-fix-dry-run"     light -uiDemo -route fix:clock-941 -state fix-dry
shot "45-appearance"      light -uiDemo -route appearance
shot "45-appearance-dark" dark  -uiDemo -route appearance
shot "46-engine"          light -uiDemo -route engine
for theme in millennium pinstripe wallpaper; do
  look=light; [ "$theme" = wallpaper ] && look=dark
  shot "47-lab-$theme"    "$look" -uiDemo -tab lab -state checked -theme "$theme"
  shot "47-studio-$theme" "$look" -uiDemo -tab studio -theme "$theme"
  shot "47-more-$theme"   "$look" -uiDemo -tab more -theme "$theme"
  shot "47-fix-$theme"    "$look" -uiDemo -route fix:clock-941 -theme "$theme"
  shot "47-receipt-$theme" "$look" -uiDemo -route receipt:213 -theme "$theme"
done
xcrun simctl ui "$UDID" content_size accessibility-extra-large
shot "48-home-large-text"   light -uiDemo -tab home -state checked
shot "48-studio-large-text" light -uiDemo -tab studio
shot "48-lab-large-text"    light -uiDemo -tab lab -state checked
shot "48-fix-large-text"    light -uiDemo -route fix:clock-941
xcrun simctl ui "$UDID" content_size large
fi

if [[ "${ASSAY_CAPTURE_SET:-all}" == "brand-audit" ]]; then
  shot "01-home-wallpaper" dark -uiDemo -tab home -theme wallpaper
  shot "01-home-millennium" light -uiDemo -tab home -theme millennium
  shot "01-home-pinstripe" light -uiDemo -tab home -theme pinstripe
  xcrun simctl ui "$UDID" content_size accessibility-extra-extra-extra-large
  shot "32-studio-accessibility" light -uiDemo -tab studio -theme light
  shot "33-onboarding-accessibility" dark -onboarding -theme dark
  xcrun simctl ui "$UDID" content_size large
fi
# Contact sheet for quick review
python3 - "$OUT" <<'PY'
import sys, pathlib
out = pathlib.Path(sys.argv[1])
imgs = sorted(p.name for p in out.glob("*.png"))
rows = "\n".join(f'<td align="center"><img src="{n}" width="200"><br><sub>{n[:-4]}</sub></td>' + ("</tr><tr>" if (i+1) % 4 == 0 else "") for i, n in enumerate(imgs))
(out / "README.md").write_text(f"# App screenshots\n\nRendered by CI in the iOS Simulator (9:41 status bar; device-workflow screens use iPhone mode).\n\n<table><tr>{rows}</tr></table>\n")
PY
echo "Done: $(ls "$OUT"/*.png | wc -l) screenshots"
