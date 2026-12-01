#!/bin/zsh
# Usage: scripts/test.sh [core|ios|all] [swift test args...]
#   core (default) — PomoCore logic on the Mac via `swift test`. Seconds.
#   ios            — the thin app-hosted layer (PomoMovesTests) on a simulator.
#   all            — both; run before committing.
set -euo pipefail
cd "${0:A:h}/.."

mode=${1:-core}; (( $# )) && shift

run_core() { (cd PomoCore && swift test "$@") }

run_ios() {
  local name=${POMO_SIM:-"iPhone 17 Pro"}
  # Device names repeat across iOS runtimes; take the newest runtime's copy.
  local udid=${POMO_SIM_ID:-$(xcrun simctl list devices available -j | /usr/bin/python3 -c '
import json, re, sys
name = sys.argv[1]
def ver(runtime): return [int(n) for n in re.findall(r"\d+", runtime.split("iOS-")[-1])]
devs = [(ver(rt), d["udid"]) for rt, ds in json.load(sys.stdin)["devices"].items()
        if "iOS" in rt for d in ds if d["name"] == name]
print(max(devs)[1] if devs else "")' "$name")}
  [[ -n $udid ]] || { echo "No available simulator named '$name' (set POMO_SIM or POMO_SIM_ID)" >&2; exit 1; }
  local dest="platform=iOS Simulator,id=$udid"
  # Booting up front avoids "test runner hung before establishing connection".
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcodebuild build-for-testing -scheme PomoWorkout -destination "$dest" -quiet
  xcodebuild test-without-building -scheme PomoWorkout -destination "$dest" \
    -only-testing:PomoMovesTests -parallel-testing-enabled NO -quiet
}

case $mode in
  core) run_core "$@" ;;
  ios)  run_ios ;;
  all)  run_core "$@" && run_ios ;;
  *)    echo "usage: $0 [core|ios|all]" >&2; exit 2 ;;
esac
