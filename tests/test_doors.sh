#!/bin/sh
# test_doors.sh — every door listed in README "Requirements and floor" must probe WORKS or
# REASON at the base floor (never CRASH, never SILENT), and the host-key seam must print a
# NON-EMPTY machine key there (an empty key means the hash tool was missing and the hook
# silently wrote global-reconciled- markers). Run: sh tests/test_doors.sh
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HERE/.." && pwd)
fail=0
STEPS=$(mktemp)
printf 'true\n' > "$STEPS"

probe() { # <name> <cmd>
  name=$1; cmd=$2
  out=$(floor-sandbox.sh macos "$STEPS" --probe "$cmd" 2>/dev/null | tail -1)
  case $out in
    WORKS*|REASON*) printf 'ok   %s: %s\n' "$name" "$out" ;;
    *) printf 'FAIL %s: %s\n' "$name" "$out"; fail=1 ;;
  esac
}

probe hook "CLAUDE_PLUGIN_ROOT='$ROOT' bash '$ROOT/hooks/reconcile-check.sh'"

# host-key seam at the base floor: the machine key must be a non-empty hex string.
# Without --probe the sandbox writes step output to <run>/step-01.out (not stdout).
KEYSTEPS=$(mktemp)
printf 'NHC_EMIT_HOST_KEY=1 CLAUDE_PLUGIN_ROOT=%s bash "%s/hooks/reconcile-check.sh" </dev/null\n' \
  "$ROOT" "$ROOT" > "$KEYSTEPS"
run_dir=$(floor-sandbox.sh macos "$KEYSTEPS" 2>/dev/null | sed -n 's/.*summary: \(.*\)\/summary\.txt/\1/p')
keyout=$(grep -E '^(machine|legacy) ' "$run_dir/step-01.out" 2>/dev/null | head -2)
rm -f "$KEYSTEPS"
if printf '%s\n' "$keyout" | grep -qE '^machine [0-9a-f]+$'; then
  printf 'ok   host-key: non-empty at base floor (%s)\n' "$(printf '%s\n' "$keyout" | head -1)"
else
  printf 'FAIL host-key: empty or non-hex at base floor: %s\n' "$keyout"; fail=1
fi

rm -f "$STEPS"
if [ "$fail" -eq 0 ]; then
  echo "all doors WORKS/REASON at the base floor, host key non-empty"
fi
exit "$fail"
