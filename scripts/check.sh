#!/usr/bin/env bash
# Run the checks that need no simulator, network or iPhone. They use made-up files and never touch yours.
#   scripts/check.sh                       every check
#   scripts/check.sh scenes file-vault     only these
#   scripts/check.sh --list                their names, which match the folders in tests/
# Needs a Mac with Xcode. Carries on after a failure, then ends with an error.
set -uo pipefail
cd "$(dirname "$0")/.."
BUILD=$(mktemp -d); trap 'rm -rf "$BUILD"' EXIT
WANTED=" $* "; FAILED=""; RAN=0

check() { # name, command...
  local name="$1"; shift
  if [[ "$WANTED" == *" --list "* ]]; then echo "$name"; return; fi
  [[ "$WANTED" == "  " || "$WANTED" == *" $name "* ]] || return 0
  RAN=$((RAN + 1))
  if "$@" > "$BUILD/log" 2>&1; then echo "  ✓ $name"; else FAILED="$FAILED $name"; echo "  ✗ $name"; sed 's/^/    /' "$BUILD/log"; fi
}

builds() { # Swift files that make one small program, which then runs
  swiftc -swift-version 5 -parse-as-library "$@" -o "$BUILD/program" && "$BUILD/program"
}

canvas() {
  swiftc -swift-version 5 -parse-as-library App/Features/Canvas/CanvasArchive.swift App/Features/Signet/SignetZip.swift tests/canvas/Fixture.swift \
    -o "$BUILD/canvas" && "$BUILD/canvas" App/ArtResources/AssayCanvasSample.zip
}

signer_preflight() {
  swiftc App/Features/Signet/SignerPreflightRules.swift App/Features/Signet/SignerPreflightEnvelope.swift tests/signer-preflight/main.swift \
    -o "$BUILD/signer" && "$BUILD/signer"
}

# Changes, receipts and undo
check readiness-operations sh tests/readiness-operations/run.sh
check rollback-review      builds App/Core/Operations.swift tests/rollback-review/Fixture.swift
check receipt-calendar     builds App/Features/Lab/ReceiptCalendar.swift tests/receipt-calendar/Fixture.swift
check preset-files         builds App/Core/Catalog.swift App/Features/PresetFiles/PortableEdits.swift tests/preset-files/Fixture.swift
check display-preset       builds App/Features/DisplayPreset/DisplayPresetCopy.swift tests/display-preset/Fixture.swift
check display-check        sh tests/display-check/run.sh
check test-bench           builds App/Features/TestBench/BenchArchive.swift tests/test-bench/Fixture.swift
check crash-review         builds App/Features/CrashReview/CrashReview.swift tests/crash-review/Fixture.swift

# Scenes, pictures and files
check scenes               sh tests/scenes/smoke.sh
check scene-transfer       sh tests/scene-transfer/smoke.sh
check layout-studio        sh tests/layout-studio/smoke.sh
check palette-lab          sh tests/palette-lab/smoke.sh
check canvas               canvas
check file-vault           sh tests/file-vault/run.sh

# Signing, network and money
check macho                builds App/Features/Signet/SignetBinaryEvidence.swift tests/macho/Fixture.swift
check signer-preflight     signer_preflight
check apple-team           builds App/Features/AppleTeam/TeamPortal.swift tests/apple-team/TeamFixture.swift
check build-library        sh tests/build-library/run.sh
check readiness-network    sh tests/readiness-network/run.sh
check card-model           builds App/Features/CardArt/CardModel.swift tests/card-model/Fixture.swift
check supporter            sh tests/supporter/run.sh

# The Mac helper, the Minis server and this repository
check usb-handoff          sh tests/usb-handoff/run.sh
check mac-helper           python3 -m unittest discover -s Mac/usb-backup -p 'test_*.py'
check mac-helper-package   python3 scripts/package-mac-helper.py --check
check minis                python3 -m unittest discover -s integrations/minis/tests
check capture-check        python3 -m unittest discover -s tests/capture-check
check brand                python3 scripts/check-fold-assets.py
check links                python3 scripts/check-links.py

[[ "$WANTED" == *" --list "* ]] && exit 0
if [ "$RAN" = 0 ]; then echo "No check has that name. scripts/check.sh --list shows them all."; exit 1; fi
if [ -n "$FAILED" ]; then echo "Failed:$FAILED"; exit 1; fi
echo "All $RAN passed"
