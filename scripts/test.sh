#!/bin/zsh
# Usage: scripts/test.sh [core|ios|ui|lint|all] [swift test args...]
#   core (default) — PomoCore logic on the Mac via `swift test`. Seconds.
#   ios            — the thin app-hosted layer (PomoMovesTests) on a simulator.
#   ui             — the UI tests (PomoMovesUITests) on a simulator. Minutes.
#   lint           — swift-format check against .swift-format.
#   all            — lint, core and ios; run before committing.
# Compiler warnings fail the build in every mode.
set -euo pipefail
cd "${0:A:h}/.."

mode=${1:-core}; (( $# )) && shift

# Fix lint findings with: swift format format -i -r <the same paths>
swift_sources=(PomoMoves PomoMovesWidget PomoWorkoutShared PomoMovesTests PomoMovesUITests
  PomoCore/Sources PomoCore/Tests PomoCore/Package.swift)

run_lint() { swift format lint --strict -r "${swift_sources[@]}" }

run_core() { (cd PomoCore && swift test -Xswiftc -warnings-as-errors "$@") }

# Usage: run_simulator_tests <test target>
run_simulator_tests() {
  local target=$1
  local name=${POMO_SIM:-"iPhone 17 Pro"}
  # Device names repeat across iOS runtimes; take the newest runtime's copy.
  # If the name isn't installed (e.g. on a CI runner), use the newest iPhone.
  local udid=${POMO_SIM_ID:-$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, re, sys
name = sys.argv[1]
def ver(runtime): return [int(n) for n in re.findall(r"\d+", runtime.split("iOS-")[-1])]
ios = [(ver(rt), d) for rt, ds in json.load(sys.stdin)["devices"].items() if "iOS" in rt for d in ds]
named = [(v, d["udid"]) for v, d in ios if d["name"] == name]
iphones = [(v, d["udid"]) for v, d in ios if d["name"].startswith("iPhone")]
pick = named or iphones
print(max(pick)[1] if pick else "")' "$name")}
  [[ -n $udid ]] || { echo "No available simulator named '$name' (set POMO_SIM or POMO_SIM_ID)" >&2; exit 1; }
  local dest="platform=iOS Simulator,id=$udid"
  # Booting up front avoids "test runner hung before establishing connection".
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  # Simulator builds don't need signing; skipping it lets CI build without
  # your Apple account.
  # POMO_DERIVED_DATA pins the build folder (CI caches it); unset = Xcode's default.
  local dd=(); [[ -n ${POMO_DERIVED_DATA:-} ]] && dd=(-derivedDataPath "$POMO_DERIVED_DATA")
  xcodebuild build-for-testing -scheme PomoMoves -destination "$dest" "${dd[@]}" -quiet \
    CODE_SIGNING_ALLOWED=NO SWIFT_TREAT_WARNINGS_AS_ERRORS=YES
  xcodebuild test-without-building -scheme PomoMoves -destination "$dest" "${dd[@]}" \
    -only-testing:"$target" -parallel-testing-enabled NO -quiet
}

case $mode in
  core) run_core "$@" ;;
  ios)  run_simulator_tests PomoMovesTests ;;
  ui)   run_simulator_tests PomoMovesUITests ;;
  lint) run_lint ;;
  all)  run_lint && run_core "$@" && run_simulator_tests PomoMovesTests ;;
  *)    echo "usage: $0 [core|ios|ui|lint|all]" >&2; exit 2 ;;
esac
