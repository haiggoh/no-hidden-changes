#!/usr/bin/env bash
# .rtc/pre-flight.sh — no-hidden-changes' extra ship gates, before anything ships.
#
# lib/spawn/ is the vendored spawn kit (K9b, plan 2026-12-12-native-surface-spawning),
# copied from run-to-completion by door-kit and NEVER edited here. This gate re-checks
# the manifest checksums AND staleness against the rtc source
# (`door-kit check --kit spawn --against "$RTC_ROOT" .`): exit 1 edited/missing,
# 3 stale, 4 the rtc source is unavailable. Inside a release the rtc source MUST
# exist — a missing source is a FAIL, never a skip, because a gate that would cover
# nothing looks identical to a clean gate. RTC_ROOT comes from the env or is
# self-discovered as the run-to-completion checkout next to this repo's canonical
# checkout (releases run from a git worktree on the dev Mac only, so no hardcoded
# path is needed).
#
# The portable/ package also carries lib/spawn (scripts/sudo-in-terminal.sh needs
# the kit next to itself), so a stale portable/ fails here too rather than shipping
# an installed copy whose kit is missing.
#
# Env: RTC_ROOT — the run-to-completion checkout (optional; self-discovered otherwise)
# Usage: ./.rtc/pre-flight.sh   (run by rtc-ship.sh from the repo root)
# --help must never run the real work: parse args before anything else.
case "${1:-}" in
  -h|--help)
    printf 'Usage: bash %s [--help]\n\n%s\n' "$0" \
      ".rtc/pre-flight.sh — extra ship gates rtc-ship.sh runs before packaging: the vendored-kit gate (door-kit check --kit spawn --against \$RTC_ROOT) and the portable/ freshness backstop (build-portable.py --check). Env: RTC_ROOT overrides the run-to-completion checkout."
    exit 0 ;;
  "") ;;
  *) printf 'Usage: bash %s [--help]  (unknown argument: %s)\n' "$0" "$1" >&2; exit 2 ;;
esac

set -uo pipefail

# ---- the vendored spawn kit (K9b) ----------------------------------------------------
if [ ! -f lib/spawn/door-kit.json ]; then
  echo "✖ lib/spawn/door-kit.json is missing — scripts/sudo-in-terminal.sh opens its window through the vendored spawn kit; re-vendor it with: \$RTC_ROOT/bin/door-kit vendor --kit spawn ." >&2
  exit 1
fi
RTC_ROOT="${RTC_ROOT:-}"
if [ -z "$RTC_ROOT" ]; then
  _common="$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
  if [ -n "$_common" ] && [ "$(basename "$_common")" = ".git" ]; then
    RTC_ROOT="$(dirname "$(dirname "$_common")")/run-to-completion"
  fi
fi
if [ -z "$RTC_ROOT" ] || [ ! -x "$RTC_ROOT/bin/door-kit" ]; then
  echo "✖ vendored kit present but the run-to-completion source is unavailable (RTC_ROOT=${RTC_ROOT:-<unresolved>}, no bin/door-kit) — FAIL (release gate; set RTC_ROOT to the run-to-completion checkout)" >&2
  exit 1
fi
# NB: never `if ! cmd; then _rc=$?` — ! inverts the status, so $? is 0 there;
# capture with || so a hand-edited/stale kit fails the release with door-kit's rc.
_dk_rc=0
"$RTC_ROOT/bin/door-kit" check --kit spawn --against "$RTC_ROOT" . || _dk_rc=$?
if [ "$_dk_rc" != 0 ]; then
  echo "✖ door-kit check FAILED (rc=$_dk_rc): the vendored lib/spawn was hand-edited, is stale vs $RTC_ROOT, or the rtc source is unavailable (exit 4) — re-vendor with: $RTC_ROOT/bin/door-kit vendor --kit spawn ." >&2
  exit "$_dk_rc"
fi
echo "✓ door-kit check: lib/spawn clean and current vs $RTC_ROOT"

# ---- portable/ freshness (it now carries lib/spawn) ----------------------------------
if ! python3 scripts/build-portable.py --check >/dev/null 2>&1; then
  echo '✖ portable/ is stale — run: python3 scripts/build-portable.py (then commit portable/)' >&2
  exit 1
fi
echo "✓ portable/ is a fresh build (lib/spawn included)"
exit 0