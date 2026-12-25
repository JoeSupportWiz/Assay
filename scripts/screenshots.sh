#!/usr/bin/env bash
# Render the app's screens in the iOS Simulator.
# Usage: scripts/screenshots.sh <path/to/Assay.app> <out-dir>
# ASSAY_CAPTURE_SET picks what to render. "all" is these three together, and each can run on its own:
#   pages   every screen as it opens, in light and dark
#   states  what screens look like once something has happened, and the lower half of long pages
#   themes  the other themes, large text and Increase Contrast
# "sizes" is on its own: the main screens on the smallest and the largest iPhone.
# "starts" photographs nothing worth keeping. It opens every tab on up to eight iPhones that have only just started, when iOS is at its busiest, to see that Assay always gets going.
# "iphone" is the app as a real iPhone shows it: no samples, and nothing saved yet.
# "asks" is what Assay asks before it throws something away, and the file picker it opens.
# "returns" leaves Assay in the middle of something, with the privacy lock on, and changes the look halfway. Everything has to be there afterwards, and nothing may show while it is locked. It films the lock too, and saves the picture iOS keeps of Assay for the app switcher.
# "openings" photographs nothing either. It times how long Assay stops answering as each tab and page opens, the first time and four times more, and notes what the slower ones were doing.
# "moves" films Assay as it welcomes someone, changes tabs, opens and closes pages, runs a check and a fix, finds things, and changes its look, to be watched one frame at a time.
# ASSAY_IOS=18 uses the newest iOS 18 on this Mac instead of the newest iOS. Any version that is installed will do.
# A page that never comes, or an app that quits, is named at the end and fails the run. The picture is kept, and the log says what the app and iOS were doing.
set -euo pipefail
APP="$1"; OUT="$2"; SET="${ASSAY_CAPTURE_SET:-all}"
BUNDLE=com.joesupportwiz.assay
HERE=$(cd "$(dirname "$0")" && pwd)
EMPTY=""; SINCE=""; LOOK=light
mkdir -p "$OUT"

RUNTIME=$(xcrun simctl list runtimes -j | python3 -c '
import json, sys
want = sys.argv[1]
found = [x["identifier"] for x in json.load(sys.stdin)["runtimes"] if x["platform"] == "iOS" and x["isAvailable"] and want in ("", x["version"].split(".")[0])]
print(found[-1]) if found else sys.exit(f"No iOS {want} simulator on this Mac")' "${ASSAY_IOS:-}")
UDID=""
finish() {
  [ -n "$UDID" ] || return 0
  xcrun simctl shutdown "$UDID" >/dev/null 2>&1 || true; xcrun simctl delete "$UDID" >/dev/null 2>&1 || true; UDID=""
  rm -f "$OUT"/.home-*.png
}
trap finish EXIT
start() { # usual, smallest or largest: a fresh iPhone of that kind with the app on it
  finish
  local type
  type=$(xcrun simctl list devicetypes -j | python3 -c '
import json, sys
phones = [(x["name"], x["identifier"]) for x in json.load(sys.stdin)["devicetypes"] if x["name"].startswith("iPhone")]   # newest first
pick = {"usual": lambda n: "Pro" in n and "Max" not in n, "smallest": lambda n: "SE" in n, "largest": lambda n: "Pro Max" in n}[sys.argv[1]]
found = [i for n, i in phones if pick(n)]
print(found[-1] if sys.argv[1] == "usual" else found[0])' "$1")
  echo "Runtime $RUNTIME · device $type"
  UDID=$(xcrun simctl create AssayShots "$type" "$RUNTIME")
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
  homescreens
}

snap() { xcrun simctl io "$UDID" screenshot "$1" >/dev/null; }
check() { python3 "$HERE/capture_check.py" "$@"; }

# The Home Screen in both looks, once it has come to rest. On a busy Mac it can still be there long after Assay was opened, and then it isn't a page.
homescreens() {
  local look now="$OUT/.home-now.png"
  for look in light dark; do
    xcrun simctl ui "$UDID" appearance "$look"; sleep 3; snap "$OUT/.home-$look.png"
    for wait in $(seq 20); do
      sleep 1; snap "$now"
      if ! check empty "$now" && check page "$now" "$OUT/.home-$look.png" 0.5; then break; fi
      mv "$now" "$OUT/.home-$look.png"
    done
  done
  rm -f "$now"
}
# Nothing of Assay to see: an empty page, or still the Home Screen. A page of Assay has no line in common with that, while iOS never draws its own glass twice alike.
missing() { check empty "$1" || check page "$1" "$OUT/.home-$LOOK.png" 0.8; }

# What iOS did with the app and its window since it was last asked to open it.
story() {
  local about='eventMessage CONTAINS[c] "scene" OR eventMessage CONTAINS[c] "launch" OR eventMessage CONTAINS[c] "foreground" OR eventMessage CONTAINS[c] "terminat"'
  xcrun simctl spawn "$UDID" log show --start "$SINCE" --style compact --info --predicate "(process == \"Assay\" OR (process == \"SpringBoard\" AND eventMessage CONTAINS \"$BUNDLE\")) AND ($about)" 2>/dev/null | grep '^20' \
    | grep -vE ':(KeyboardFocus|SceneExtension|ZStack|AppDataStore|KBProxyForwarding|TraitsArbiter|AppProtection|ContinuitySession|Events|framework)\]' | cut -c1-300 | head -n 300 | sed 's/^/    /' || true
}

# What the app is doing while its page stays empty: whether it runs at all, how hard, where its main thread is, what became of its window, and whether the page comes when Assay is asked for once more.
stuck() {
  local pid report="${TMPDIR:-/tmp}/assay-stuck.txt"
  story
  pid=$(xcrun simctl spawn "$UDID" launchctl list | awk -v app="$BUNDLE" 'index($3, app) { print $1; exit }')
  [[ "$pid" =~ ^[0-9]+$ ]] || { echo "    The app isn't running."; return 0; }
  ps -o pid,state,%cpu,time,etime -p "$pid" | sed 's/^/    /' || true
  rm -f "$report"
  sample "$pid" 2 -file "$report" >/dev/null 2>&1 || sudo -n sample "$pid" 2 -file "$report" >/dev/null 2>&1 || true
  [ -s "$report" ] && sed -n '/^Call graph/,/^Total number/p' "$report" | cut -c1-220 | head -260 || echo "    No sample could be taken."
  xcrun simctl launch "$UDID" "$BUNDLE" >/dev/null || true; sleep 5; snap "$report.png"
  if missing "$report.png"; then echo "    Asked for again, it still doesn't come."; else echo "    Asked for again, the page is there."; fi
}

rest() { # picture: takes it again until two in a row are the same. A page with a running clock never rests, so it gets a few tries and keeps the last one.
  local before="$OUT/.before.png"
  for attempt in 1 2 3 4 5; do
    mv "$1" "$before"; sleep 0.7; snap "$1"
    if check same "$before" "$1"; then break; fi
  done
  rm -f "$before"
}

shot() { # name, appearance, args...
  local name="$1" now="$OUT/$1.png" pid; LOOK="$2"; shift 2
  # The app remembers its theme between launches, so every shot names one.
  [[ " $* " == *" -theme "* ]] || set -- "$@" -theme auto
  SINCE=$(date '+%Y-%m-%d %H:%M:%S')
  xcrun simctl ui "$UDID" appearance "$LOOK"
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  pid=$(xcrun simctl launch "$UDID" "$BUNDLE" "$@" | awk '{ print $NF }')
  # A page that is scrolled starts moving once it has settled.
  if [[ " $* " == *" -scroll "* ]]; then sleep "${WAIT:-7}"; else sleep "${WAIT:-4}"; fi
  # A simulator that has just started can take half a minute to show an app for the first time, so a page gets well over a minute to come.
  snap "$now"
  for wait in $(seq 20); do missing "$now" || break; sleep 3; snap "$now"; done
  rest "$now"
  if missing "$now"; then EMPTY="$EMPTY $name"; echo "  ✗ $name never came"; stuck
  elif ! kill -0 "$pid" 2>/dev/null; then EMPTY="$EMPTY $name"; echo "  ✗ $name: Assay quit"; stuck
  else echo "  ✓ $name"; fi
}

opens() { # name, appearance, args...
  local name="$1" now="$OUT/.start.png" began=$SECONDS pid; LOOK="$2"; shift 2
  SINCE=$(date '+%Y-%m-%d %H:%M:%S')
  xcrun simctl ui "$UDID" appearance "$LOOK"
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  pid=$(xcrun simctl launch "$UDID" "$BUNDLE" "$@" | awk '{ print $NF }')
  sleep 1.5
  for attempt in $(seq 45); do
    snap "$now"
    if ! missing "$now"; then echo "  ✓ $name, $((SECONDS - began)) s, of which the app worked$(ps -o time= -p "$pid" || true)"; rm -f "$now"; return 0; fi
    sleep 1
  done
  EMPTY="$EMPTY $name"; echo "  ✗ $name never came"; mv "$now" "$OUT/$name.png"; stuck
}

if [[ "$SET" == starts ]]; then
  # The whole run gets an hour. After forty-five minutes a slow Mac begins no other iPhone.
  for round in 1 2 3 4 5 6 7 8; do
    [ "$SECONDS" -lt 2700 ] || break
    phones=$round
    start usual
    for theme in light millennium; do
      for tab in home scenes studio lab more; do shot "start-$round-$tab-$theme" light -uiDemo -tab "$tab" -theme "$theme"; done
    done
    if [ -n "$EMPTY" ]; then echo "::error::These starts never showed a page:$EMPTY"; exit 1; fi
  done
  echo "Every start showed a page. Fresh iPhones: $phones, starts: $((phones * 10))"; exit 0
fi

film() { # name, seconds, args...
  local name="$1" long="$2" camera; shift 2
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl io "$UDID" recordVideo --codec h264 --force "$OUT/$name.mp4" >/dev/null 2>&1 & camera=$!
  sleep 4; xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null; sleep "$long"
  kill -INT "$camera" || true; for wait in $(seq 20); do kill -0 "$camera" 2>/dev/null || break; sleep 1; done
  if [ -s "$OUT/$name.mp4" ]; then echo "  ✓ $name"; else EMPTY="$EMPTY $name"; echo "  ✗ $name wasn't filmed"; fi
}

leaves() { # name, args...: goes to Settings and comes back, five times. Assay has to be locked each time, however slow the Mac is, until the script opens it.
  local name="$1" key; shift
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
  xcrun simctl launch "$UDID" "$BUNDLE" "$@" >/dev/null
  # It opens by itself this once. What was open counts from then on, so wait for a page that isn't the lock, and let it settle.
  for attempt in $(seq 40); do
    sleep 2; snap "$OUT/$name-before.png"
    missing "$OUT/$name-before.png" || check page "$OUT/locked.png" "$OUT/$name-before.png" 0 || break
  done
  sleep 6; snap "$OUT/$name-before.png"
  key="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/tmp/unlock"
  for round in 1 2 3 4 5; do
    xcrun simctl launch "$UDID" com.apple.Preferences >/dev/null; sleep 4
    # A slow Mac can still be sliding Assay in, with the picture iOS kept of it.
    xcrun simctl launch "$UDID" "$BUNDLE" >/dev/null; sleep 3; snap "$OUT/$name-locked.png"; rest "$OUT/$name-locked.png"
    touch "$key"; sleep 5; snap "$OUT/$name-after.png"
    alike "locked" "$name-locked"        "something shows through the privacy lock"
    alike "$name-before" "$name-after"   "what was open is gone"
    if [ -n "$LOST" ]; then return 0; fi
  done
}
alike() { # one, other, what it means if they differ. From iOS 26 there is glass on a page, and no two pictures of it are quite alike.
  local leeway=0.02; case "$RUNTIME" in *iOS-1[78]-*) ;; *) leeway=0.2;; esac
  case "$2" in *-locked) leeway=0;; esac
  if check page "$OUT/$1.png" "$OUT/$2.png" "$leeway"; then echo "  ✓ $1 and $2 are the same"; else echo "  ✗ $1 and $2 differ: $3"; LOST="$LOST $2"; fi
}

kept() { # name: what iOS has photographed for the app switcher since Assay was left
  local n=0 file
  while IFS= read -r file; do
    n=$((n + 1))
    sips -s format png "$file" --out "$OUT/$1-$n.png" >/dev/null 2>&1 || { echo "  This Mac can't read ${file##*/}, so it is kept as it is"; cp "$file" "$OUT/$1-$n.${file##*.}"; }
  done < <(find "$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/Library/SplashBoard" -type f -newer "$OUT/.left" ! -path '*downscaled*' 2>/dev/null)
  echo "  $1: $n kept for the app switcher"
}

if [[ "$SET" == returns ]]; then
  LOST=""
  start usual
  shot "locked"           light -uiDemo -state locked
  leaves "scene"          -uiDemo -tab scenes -state scene-draft,lock-round -theme auto
  shot "canvas-pinstripe" light -uiDemo -route canvas -canvasSample -state canvas-replaced -theme pinstripe
  WAIT=12 shot "canvas-switched" light -uiDemo -route canvas -canvasSample -state canvas-replaced,look-round
  alike "canvas-pinstripe" "canvas-switched" "changing the look built the page again"
  shot "canvas-plain"     light -uiDemo -route canvas -canvasSample -state canvas-replaced
  WAIT=16 shot "canvas-back" light -uiDemo -route canvas -canvasSample -state canvas-replaced,look-back
  alike "canvas-plain" "canvas-back"     "the look before it left something behind"
  WAIT=8  shot "picker"      light -uiDemo -route crash-review -state crash-picker
  WAIT=16 shot "picker-lock" light -uiDemo -route crash-review -state crash-picker,lock-round
  alike "picker" "picker-lock"           "with the privacy lock on, a file can't be chosen"
  # Filmed twice: once with the cover up before Assay goes, and once without, as after a press of the side button. On the way back iOS first shows the picture it kept.
  key="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/tmp/unlock"
  for late in "" ,lock-late; do
    name="return${late:+-late}"
    (sleep 20; touch "$OUT/.left"; xcrun simctl launch "$UDID" com.apple.Preferences >/dev/null; sleep 5; kept "$name-kept"
      xcrun simctl launch "$UDID" "$BUNDLE" >/dev/null; sleep 4; touch "$key") & leaving=$!
    film "$name" 42 -uiDemo -theme auto -state "lock-round$late"; wait "$leaving" || true
  done
  rm -f "$OUT/.left"
  if [ -n "$LOST$EMPTY" ]; then echo "::error::Something was lost or showed through:$LOST$EMPTY"; exit 1; fi
  echo "Everything was still there"; exit 0
fi

if [[ "$SET" == openings ]]; then
  start usual; xcrun simctl ui "$UDID" appearance light
  opens "start-first" light -uiDemo -theme auto
  notes="$(xcrun simctl get_app_container "$UDID" "$BUNDLE" data)/tmp/moves.txt"
  tour() { # moves: opens Assay and has it note each move. Returns once it is ready to make them.
    rm -f "$notes"; xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    xcrun simctl launch "$UDID" "$BUNDLE" -uiDemo -theme auto -state timed -moves "$1" >/dev/null
    noted ready
  }
  noted() { for wait in $(seq 1000); do if grep -q "^$1" "$notes" 2>/dev/null; then return 0; fi; sleep 0.5; done; EMPTY="$EMPTY $1"; }
  report() { # name, seconds, one look every so many milliseconds
    local pid file="$OUT/opening-$1.txt"
    for wait in $(seq 200); do pid="$(pgrep -nx Assay)" && break; sleep 0.05; done
    sample "$pid" "$2" "$3" -mayDie -file "$file" >/dev/null 2>&1 || sudo -n sample "$pid" "$2" "$3" -mayDie -file "$file" >/dev/null 2>&1 || true
  }
  tabs="studio home lab home scenes home more home"
  pages="bluetooth back network back file-vault back history back bench back gild back alchemy back signet back canvas back signer-preflight back build-library back appearance back"
  # A busy Mac only ever makes an opening slower, so the quickest of the later ones says what it really takes.
  for moves in "$tabs" "$pages"; do
    tour "$moves $moves $moves $moves $moves"; noted done
    awk '/ ms, / { if (!($1 in first)) { order[++n] = $1; first[$1] = $2 } else if (!($1 in later) || $2 < later[$1]) later[$1] = $2 }
      END { for (i = 1; i <= n; i++) printf "  %-17s %5d ms the first time, then %4d ms\n", order[i], first[order[i]], later[order[i]] }' "$notes"
  done
  # Where the time went: on the way in, and as each page opens for the second time, when iOS has loaded what it needs.
  xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true; sleep 2
  (sleep 1; xcrun simctl launch "$UDID" "$BUNDLE" -uiDemo -theme auto) >/dev/null &
  report start 8 1
  for page in gild appearance signet bluetooth network; do
    tour "$page back wait wait wait $page"; noted back; report "$page" 12 1
  done
  if [ -n "$EMPTY" ]; then echo "::error::Assay never got to:$EMPTY"; exit 1; fi
  exit 0
fi

if [[ "$SET" == moves ]]; then
  start usual; xcrun simctl ui "$UDID" appearance light
  opens "start-first" light -uiDemo -theme auto
  film "move-first"  18 -onboarding -theme auto -state onboard-walk
  film "move-pages"  26 -uiDemo -theme auto -moves "lab history receipt:213 back back bluetooth back"
  film "move-studio" 26 -uiDemo -theme auto -moves "studio gild gild-staged back alchemy back more"
  film "move-check"  12 -uiDemo -theme auto -moves "check"
  film "move-fix"    26 -uiDemo -theme auto -tab lab -state fix-later -moves "check fix:clock-941 wait wait wait back"
  film "move-look"   22 -uiDemo -route appearance -theme auto -moves "look:millennium look:pinstripe look:dark look:auto"
  film "move-wear"   14 -uiDemo -theme auto -tab scenes -state scenes-saved,scene-review,scene-wear
  film "move-tools"  50 -uiDemo -theme auto -state scenes-saved,scene-late,network-late,vault-saved,alchemy-late,preflight-read \
    -moves "network wait wait back file-vault wait back scenes wait wait alchemy wait wait wait wait signer-preflight wait"
  film "move-tests"  14 -uiDemo -route network -state network-speaker -theme auto
  film "move-scenes" 20 -uiDemo -theme auto -moves "scenes layout-planner back scene-transfer back"
  if [ -n "$EMPTY" ]; then echo "::error::Not filmed:$EMPTY"; exit 1; fi
  exit 0
fi

if [[ "$SET" == asks ]]; then
  start usual
  # The question comes five seconds after the page, once a scrolled page has come to rest.
  for look in light dark; do
    WAIT=11 shot "ask-chat-$look"   "$look" -uiDemo -route alchemy -state alchemy-ask,ask
    WAIT=11 shot "ask-scene-$look"  "$look" -uiDemo -tab scenes -state scene-draft,ask
    WAIT=11 shot "ask-staged-$look" "$look" -uiDemo -route gild-staged -state ask
  done
  WAIT=11 shot "ask-clock"  light -uiDemo -route display-check -state clock-result,ask -scroll 0.7
  WAIT=11 shot "ask-delete" light -uiDemo -tab scenes -state scenes-saved,scene-review,ask -scroll 1
  WAIT=11 shot "ask-canvas" light -uiDemo -route canvas -canvasSample -state canvas-replaced,ask
  WAIT=11 shot "ask-reset"  light -uiDemo -route network -assay.network.scopeAccepted YES -state ask -scroll 1
  WAIT=11 shot "ask-abandon" light -uiIPhone -route usb-backup -state usb-pending,ask -scroll 1
  WAIT=11 shot "ask-profile" light -uiDemo -route apple-team -state team-profile,ask -scroll 1
  WAIT=11 shot "ask-picker" light -uiDemo -route crash-review -state crash-picker
  if [ -n "$EMPTY" ]; then echo "::error::These pages never came:$EMPTY"; exit 1; fi
  exit 0
fi

if [[ "$SET" == iphone ]]; then
  start usual
  for look in light dark; do
    shot "real-home-$look"       "$look" -uiIPhone -battery 82 -tab home
    shot "real-lab-$look"        "$look" -uiIPhone -tab lab -state checked
  done
  shot "real-home-lower"    light -uiIPhone -tab home -scroll 1
  shot "real-lab-lower"     light -uiIPhone -battery 82 -tab lab -state checked -scroll 1
  shot "real-studio"        light -uiIPhone -tab studio
  shot "real-scenes"        light -uiIPhone -tab scenes
  shot "real-more"          light -uiIPhone -tab more
  shot "real-engine"        light -uiIPhone -route engine
  shot "real-appearance-lower" light -uiIPhone -route appearance -scroll 1
  shot "real-diagnose"      light -uiIPhone -route diagnose
  shot "real-diagnose-typed" light -uiIPhone -route diagnose -typed "White dots follow my finger"
  shot "real-symptom"       light -uiIPhone -route symptom:clock-941
  shot "real-symptom-dots"  light -uiIPhone -route symptom:touch-dots
  shot "real-review"        light -uiIPhone -route fix:touch-dots
  shot "real-review-lower"  light -uiIPhone -route gild-review -scroll 1
  shot "real-gild"          light -uiIPhone -route gild
  shot "real-setting"       light -uiIPhone -route tweak:SBShowStatusBarOverridesForRecording
  shot "real-staged"        dark  -uiIPhone -route gild-staged
  shot "real-preset"        light -uiIPhone -route preset:recording
  shot "real-history"       light -uiIPhone -route history
  shot "real-bluetooth"     light -uiIPhone -route bluetooth
  shot "real-network"       light -uiIPhone -route network -assay.network.scopeAccepted YES
  shot "real-network-lower" light -uiIPhone -route network -assay.network.scopeAccepted YES -scroll 1
  shot "real-alchemy"       light -uiIPhone -route alchemy
  shot "real-providers"     light -uiIPhone -route ai-settings
  shot "real-minis"         light -uiIPhone -route minis-report
  # The Mac engine, and what expert mode adds.
  shot "mac-home"           light -hasOnboarded YES -engineMode mac -tab home
  shot "mac-lab"            light -hasOnboarded YES -engineMode mac -tab lab
  shot "mac-review"         light -hasOnboarded YES -engineMode mac -route fix:touch-dots
  shot "mac-engine"         light -hasOnboarded YES -engineMode mac -route engine -scroll 1
  shot "expert-setting"     light -uiDemo -expertMode YES -route tweak:SBShowStatusBarOverridesForRecording -scroll 1
  # Last, because a dry run leaves a receipt.
  shot "real-dry-run"       light -uiIPhone -route fix:touch-dots -state fix-dry
  shot "real-history-after" light -uiIPhone -route history
  if [ -n "$EMPTY" ]; then echo "::error::These pages never came:$EMPTY"; exit 1; fi
  exit 0
fi

if [[ "$SET" == sizes ]]; then
  for size in smallest largest; do
    start "$size"
    shot "99-$size-onboarding" light -onboarding
    shot "99-$size-home"       light -uiDemo -tab home -state checked
    shot "99-$size-studio"     light -uiDemo -tab studio
    shot "99-$size-scenes"     dark  -uiDemo -tab scenes -state scenes-saved
    shot "99-$size-lab"        light -uiDemo -tab lab -state checked
    shot "99-$size-more"       dark  -uiDemo -tab more
    shot "99-$size-gild"       light -uiDemo -route gild-staged
    shot "99-$size-review"     light -uiDemo -route fix:clock-941
    WAIT=8 shot "99-$size-result" light -uiDemo -route fix:clock-941 -state fix-result
    shot "99-$size-canvas"     light -uiDemo -route canvas -canvasSample
    shot "99-$size-cards"      light -uiDemo -route cards
    shot "99-$size-alchemy"    dark  -uiDemo -route alchemy -state alchemy-ask
    shot "99-$size-clock"      light -uiDemo -route display-check -state clock-result
    shot "99-$size-locked"     light -uiDemo -state locked
    shot "99-$size-old-home"   light -uiDemo -tab home -theme millennium
    shot "99-$size-old-signet" light -uiDemo -route signet -theme pinstripe
  done
else
  start usual
fi

[[ "$SET" == states || "$SET" == themes || "$SET" == sizes ]] || for look in light dark; do
  if [[ "$SET" == "device-workflows" ]]; then
    shot "38-workbench-home-$look" "$look" -uiIPhone -tab home
    shot "39-workbench-studio-$look" "$look" -uiIPhone -tab studio
    shot "40-receipt-calendar-$look" "$look" -uiDemo -route history
    shot "35-display-preset-$look" "$look" -uiIPhone -route display-preset
    shot "36-usb-handoff-$look" "$look" -uiIPhone -route usb-backup
    shot "37-clock-check-$look" "$look" -uiIPhone -route display-check
    continue
  fi
  if [[ "$SET" == "brand-audit" ]]; then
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
  if [[ "$SET" == "all" || "$SET" == "pages" || "$SET" == "acceptance" ]]; then
    shot "25-preset-files-$look" "$look" -uiDemo -route preset-files
    shot "26-privacy-lock-$look" "$look" -uiDemo -route privacy-lock
    shot "28-build-library-$look" "$look" -uiDemo -route build-library
    shot "27-supporter-$look" "$look" -uiDemo -route supporter
  fi
  if [[ "$SET" == "acceptance" ]]; then continue; fi
  if [[ "$SET" != "four-utilities" ]]; then
    shot "23-canvas-$look" "$look" -uiDemo -route canvas -canvasSample
    shot "24-cards-$look" "$look" -uiDemo -route cards
  fi
  shot "22-apple-team-$look" "$look" -uiDemo -route apple-team
  if [[ "$SET" == "studio" ]]; then continue; fi
  shot "18-clock-evidence-$look" "$look" -route display-check -uiDemo
  shot "19-file-vault-$look" "$look" -route file-vault -uiDemo
  shot "20-scenes-library-$look" "$look" -tab scenes -uiDemo
  shot "21-signer-preflight-$look" "$look" -route signer-preflight -uiDemo
  if [[ "$SET" == "four-utilities" ]]; then continue; fi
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
if [[ "$SET" == all || "$SET" == states ]]; then
  for look in light dark; do
    shot "41-home-checked-$look" "$look" -uiDemo -tab home -state checked
    shot "42-lab-checked-$look"  "$look" -uiDemo -tab lab -state checked
    WAIT=8 shot "43-fix-result-$look" "$look" -uiDemo -route fix:clock-941 -state fix-result
    shot "44-receipt-$look"      "$look" -uiDemo -route receipt:213
    shot "45-appearance-$look"   "$look" -uiDemo -route appearance
  done
  shot "41-home-lower"       light -uiDemo -tab home -state checked -scroll 1
  shot "42-lab-lower"        light -uiDemo -tab lab -state checked -scroll 1
  shot "43-fix-running"      light -uiDemo -route fix:clock-941 -state fix-running
  shot "43-fix-dry-run"      light -uiDemo -route fix:clock-941 -state fix-dry
  shot "46-engine"           light -uiDemo -route engine
  shot "50-gild-lower"       light -uiDemo -route gild -scroll 0.62
  shot "51-gild-unread"      light -uiIPhone -route gild -scroll 0.3
  shot "52-setting-staged"   dark  -uiDemo -route tweak:SBMinimumLockscreenIdleTime -state setting-staged
  shot "53-preset"           light -uiDemo -route preset:desk
  shot "54-preset-import"    light -uiDemo -route preset-files -state preset-import
  shot "70-alchemy-chat"     light -uiDemo -route alchemy -state alchemy-ask
  shot "71-alchemy-consent"  light -uiDemo -route alchemy -state alchemy-consent
  shot "72-alchemy-no-key"   dark  -uiDemo -route alchemy -state alchemy-live,alchemy-ask
  shot "73-alchemy-setup"    light -uiDemo -route alchemy -state alchemy-live,alchemy-setup
  shot "74-ai-provider"      light -uiDemo -route ai-settings -state ai-provider
  shot "75-signet-opening"   light -uiIPhone -route signet
  shot "75-signet-error"     dark  -uiIPhone -route signet -state signet-error
  shot "76-signet-target"    light -uiDemo -route signet -state signet-target
  shot "76-signet-lower"     light -uiDemo -route signet -scroll 0.25
  shot "77-signet-matrix"    light -uiDemo -route signet -state signet-matrix
  shot "78-signet-diff"      dark  -uiDemo -route signet -state signet-diff
  shot "79-signet-expiry"    light -uiDemo -route signet -state signet-expiry
  shot "79-signet-receipt"   light -uiDemo -route signet -state signet-receipt
  shot "80-ble-device"       light -uiDemo -route bluetooth -state ble-device
  shot "81-ble-connected"    dark  -uiDemo -route bluetooth -state ble-connected
  shot "82-ble-write"        light -uiDemo -route bluetooth -state ble-write
  shot "83-ble-sent"         light -uiDemo -route bluetooth -state ble-sent
  shot "84-ble-log"          light -uiDemo -route bluetooth -state ble-log
  shot "85-network-report"   light -uiDemo -route network -state network-report
  shot "86-network-scope"    light -uiDemo -route network -state network-scope
  shot "87-network-lost"     light -uiDemo -route network -state network-lost -scroll 0.4
  shot "88-network-expired"  dark  -uiDemo -route network -state network-expired -scroll 1
  shot "89-network-typed"    light -uiDemo -route network -state network-typed -scroll 0.7
  shot "90-file-vault"       light -uiDemo -route file-vault -state vault-saved
  # Assay remembers a request, so the page without one comes first.
  shot "67-usb-handoff"      light -uiIPhone -route usb-backup
  shot "67-mac-helper"       light -uiIPhone -route usb-backup -state mac-helper
  shot "91-usb-pending"      light -uiIPhone -route usb-backup -state usb-pending
  shot "91-usb-completed"    dark  -uiIPhone -route usb-backup -state usb-completed
  shot "91-usb-failed"       light -uiIPhone -route usb-backup -state usb-failed
  shot "92-preflight"        light -uiDemo -route signer-preflight -state preflight-read
  shot "93-builds-listed"    light -uiDemo -route build-library -state builds-listed -scroll 1
  shot "93-builds"           light -uiDemo -route build-library -state build-verified
  shot "94-team"             light -uiDemo -route apple-team -state team-review
  shot "94-team-profile"     light -uiDemo -route apple-team -state team-profile
  shot "60-scenes-saved"     light -uiDemo -tab scenes -state scenes-saved
  shot "60-scenes-saved-dark" dark -uiDemo -tab scenes -state scenes-saved
  shot "60-scenes-active"    dark  -uiDemo -tab scenes -state scenes-saved,scene-active
  shot "61-scene-editor"     light -uiDemo -tab scenes -state scene-draft
  shot "61-scene-review"     light -uiDemo -tab scenes -state scenes-saved,scene-review
  shot "62-palette-lab"      light -uiDemo -tab scenes -state palette-lab
  shot "63-layout"           light -uiDemo -route layout-planner -layoutSample
  shot "63-layout-saved"     dark  -uiDemo -route layout-planner -state layout-saved -scroll 1
  shot "63-layout-review"    light -uiDemo -route layout-planner -state layout-saved,layout-review
  shot "63-layout-guide"     light -uiDemo -route layout-planner -state layout-saved,layout-guide
  shot "64-scene-transfer"   light -uiDemo -route scene-transfer
  shot "64-scene-import"     light -uiDemo -route scene-transfer -state scene-import
  shot "65-canvas-replaced"  light -uiDemo -route canvas -canvasSample -state canvas-replaced
  shot "65-card-picture"     light -uiDemo -route cards -state card-picture
  shot "66-clock-wait"       light -uiDemo -route display-check -state clock-wait
  shot "66-clock-result"     light -uiDemo -route display-check -state clock-result
  shot "67-display-preset"   light -uiIPhone -route display-preset
  shot "67-preset-read"      light -uiDemo -route display-preset -state preset-read
  shot "68-crash-review"     light -uiDemo -route crash-review
  shot "68-crash-dark"       dark  -uiDemo -route crash-review
  shot "68-crash-example"    light -uiDemo -route crash-review -state crash-example
  shot "69-bench"            light -uiDemo -route bench
  shot "69-bench-dark"       dark  -uiDemo -route bench
  shot "69-bench-run"        light -uiDemo -route bench -state bench-run
  shot "95-minis-reviewed"   light -uiDemo -route minis-report -minisReportPreview -state minis-reviewed
  shot "96-onboarding-engine" light -onboarding -state engine-step
  shot "97-locked"           light -uiDemo -state locked
  shot "98-surfaces"         light -uiDemo -state surfaces
  shot "98-surfaces-dark"    dark  -uiDemo -state surfaces
  shot "98-surfaces-tinted"  dark  -uiDemo -state surfaces,surfaces-tinted
  shot "97-locked-dark"      dark  -uiDemo -state locked
fi
if [[ "$SET" == all || "$SET" == themes ]]; then
  for theme in millennium pinstripe wallpaper; do
    look=light; [ "$theme" = wallpaper ] && look=dark
    shot "01-home-$theme"    "$look" -uiDemo -tab home -theme "$theme"
    shot "09-gild-$theme"    "$look" -uiDemo -route gild -theme "$theme"
    shot "47-lab-$theme"     "$look" -uiDemo -tab lab -state checked -theme "$theme"
    shot "47-studio-$theme"  "$look" -uiDemo -tab studio -theme "$theme"
    shot "47-scenes-$theme"  "$look" -uiDemo -tab scenes -theme "$theme"
    shot "47-more-$theme"    "$look" -uiDemo -tab more -theme "$theme"
    shot "47-fix-$theme"     "$look" -uiDemo -route fix:clock-941 -theme "$theme"
    shot "47-receipt-$theme" "$look" -uiDemo -route receipt:213 -theme "$theme"
    shot "47-bluetooth-$theme" "$look" -uiDemo -route bluetooth -theme "$theme"
    shot "47-signet-$theme"  "$look" -uiDemo -route signet -theme "$theme"
    shot "47-signet-lower-$theme" "$look" -uiDemo -route signet -scroll 0.25 -theme "$theme"
    shot "47-clock-$theme"   "$look" -uiDemo -route display-check -state clock-result -theme "$theme"
  done
  xcrun simctl ui "$UDID" content_size accessibility-extra-large
  shot "48-home-large-text"   light -uiDemo -tab home -state checked
  shot "48-studio-large-text" light -uiDemo -tab studio
  shot "48-lab-large-text"    light -uiDemo -tab lab -state checked
  shot "48-fix-large-text"    light -uiDemo -route fix:clock-941
  shot "48-gild-large-text"   light -uiDemo -route gild
  shot "48-bluetooth-large-text" light -uiDemo -route bluetooth
  shot "48-signet-large-text" light -uiDemo -route signet
  # The largest size of all, for the places where a button could be pushed off the screen.
  xcrun simctl ui "$UDID" content_size accessibility-extra-extra-extra-large
  shot "49-locked-largest-text" light -uiDemo -state locked,lock-refused
  shot "49-staged-largest-text" light -uiDemo -route gild-staged
  shot "49-review-largest-text" light -uiDemo -route fix:clock-941 -scroll 0.4
  WAIT=8 shot "49-result-largest-text" light -uiDemo -route fix:clock-941 -state fix-result
  shot "49-receipt-largest-text" light -uiDemo -route receipt:213 -scroll 1
  shot "49-clock-largest-text" light -uiDemo -route display-check -state clock-result
  shot "49-more-largest-text" light -uiDemo -tab more -scroll 0.7
  xcrun simctl ui "$UDID" content_size large
  xcrun simctl ui "$UDID" increase_contrast enabled
  shot "55-home-contrast"    light -uiDemo -tab home -state checked
  shot "55-lab-contrast"     light -uiDemo -tab lab -state checked
  shot "55-staged-contrast"  light -uiDemo -route gild-staged
  shot "55-fix-contrast"     light -uiDemo -route fix:clock-941
  shot "55-home-contrast-dark"   dark -uiDemo -tab home -state checked
  shot "55-lab-contrast-dark"    dark -uiDemo -tab lab -state checked
  shot "55-staged-contrast-dark" dark -uiDemo -route gild-staged
  shot "55-more-contrast-dark"   dark -uiDemo -tab more
  shot "55-scenes-contrast"  light -uiDemo -tab scenes -state scenes-saved
  shot "55-home-contrast-millennium" light -uiDemo -tab home -state checked -theme millennium
  shot "55-home-contrast-pinstripe"  light -uiDemo -tab home -state checked -theme pinstripe
  shot "55-home-contrast-wallpaper"  dark  -uiDemo -tab home -state checked -theme wallpaper
  xcrun simctl ui "$UDID" increase_contrast disabled
fi

if [[ "$SET" == "brand-audit" ]]; then
  shot "01-home-wallpaper" dark -uiDemo -tab home -theme wallpaper
  shot "01-home-millennium" light -uiDemo -tab home -theme millennium
  shot "01-home-pinstripe" light -uiDemo -tab home -theme pinstripe
  xcrun simctl ui "$UDID" content_size accessibility-extra-extra-extra-large
  shot "32-studio-accessibility" light -uiDemo -tab studio -theme light
  shot "33-onboarding-accessibility" dark -onboarding -theme dark
  xcrun simctl ui "$UDID" content_size large
fi
# Contact sheet for quick review
python3 "$(dirname "$0")/screens_page.py" "$OUT"
echo "Done: $(ls "$OUT"/*.png | wc -l) screenshots"
if [ -n "$EMPTY" ]; then echo "::error::These pages never came:$EMPTY"; exit 1; fi
