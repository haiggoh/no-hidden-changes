#!/usr/bin/env bash
# Framework-free test for scripts/sudo-in-terminal.sh.
#
# The password path cannot be tested unattended, and that is fine: the three
# behaviours worth guarding are all reachable without one. The important one is
# ALREADY_SATISFIED — the script must NOT open a window when the desired state
# already holds, or the visible path degrades into a nag.
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
SCRIPT="$HERE/../scripts/sudo-in-terminal.sh"
fail=0
check() { if [ "$1" = 0 ]; then echo "  ok: $2"; else echo "  FAIL: $2"; fail=1; fi; }

[ -x "$SCRIPT" ]; check $? "script is present and executable"

# 1) --command is required
OUT="$(bash "$SCRIPT" 2>&1)"; rc=$?
[ "$rc" = 2 ]; check $? "missing --command exits 2"
case "$OUT" in *"--command is required"*) check 0 "and says why";; *) check 1 "and says why ($OUT)";; esac

# 2) an unknown argument is refused rather than ignored
OUT="$(bash "$SCRIPT" --nonsense x 2>&1)"; rc=$?
[ "$rc" = 2 ]; check $? "unknown argument exits 2"

# 3) THE KEY GUARANTEE: a satisfied --verify short-circuits before any window.
#    'sudo false' would fail loudly if it ever ran, so reaching exit 0 proves the
#    command was never dispatched.
OUT="$(bash "$SCRIPT" --command "sudo false" --verify "true" --label "should not run" 2>&1)"; rc=$?
[ "$rc" = 0 ]; check $? "satisfied --verify exits 0 without running the command"
case "$OUT" in *ALREADY_SATISFIED*) check 0 "announces ALREADY_SATISFIED";; *) check 1 "announces ALREADY_SATISFIED ($OUT)";; esac
case "$OUT" in *osascript*|*Terminal*) check 1 "opened no Terminal window";; *) check 0 "opened no Terminal window";; esac

# 4) K9b: the window opens through the vendored spawn kit, which owns the AppleScript
#    quoting (each argv word is shell-quoted there, so quotes in the command cannot
#    break out of the literal); no hand-rolled osascript path remains.
grep -q "lib/spawn/spawn.sh" "$SCRIPT"; check $? "opens through the vendored spawn kit"
grep -qF 'open --surface auto' "$SCRIPT"; check $? "the surface is auto (Herdr/terminal by environment)"
if grep -q "osascript" "$SCRIPT"; then check 1 "no hand-rolled osascript path remains"; else check 0 "no hand-rolled osascript path remains"; fi
case "$(cat "$SCRIPT")" in
  *../*) check 1 "no literal ../ (the portable closure forbids it in code files)";;
  *)     check 0 "no literal ../ (the portable closure forbids it in code files)";;
esac
grep -q -- "--verify" "$SCRIPT"; check $? "supports --verify (outcome, not assumption)"

# ---- K9b: the window opens through the vendored spawn kit (SPAWN_SINK fence) --------
# scripts/sudo-in-terminal.sh calls lib/spawn/spawn.sh open --surface auto: the kit
# picks the surface from the environment (a live Herdr terminal id -> herdr, otherwise
# Terminal) and owns the AppleScript. Every case below fences the kit with SPAWN_SINK and
# puts a fake of EVERY driver it can reach first on PATH, so no real window/tab/draft is
# opened and no real osascript/hc/launchctl runs — this also fences the pre-K9b script.
# The caller's own surface is an INPUT of the auto path (CLAUDE_CODE_ENTRYPOINT and
# HC_TERMINAL_ID are set in many sessions), so each run scrubs them with env -u, or a
# "plain" case would silently take the herdr branch.
# pwd -P on the temp dir itself: macOS /var is a symlink to /private/var, so an
# unresolved $K9B would make the cwd round-trip assertion compare against the
# unresolvable spelling.
K9B="$(cd "$(mktemp -d)" && pwd -P)"; trap 'rm -rf "$K9B"' EXIT
DRIVERS="$K9B/drivers"; DLOG="$K9B/driver-calls.log"; CFG="$K9B/cfg"; HOME_T="$K9B/home"
mkdir -p "$DRIVERS" "$CFG" "$HOME_T"
for d in osascript open hc; do
  printf '#!/bin/sh\necho "%s $*" >> "%s"\nexit 0\n' "$d" "$DLOG" > "$DRIVERS/$d"
  chmod +x "$DRIVERS/$d"
done
printf '#!/bin/sh\necho Aqua\n' > "$DRIVERS/launchctl"   # a GUI login session, deterministically
chmod +x "$DRIVERS/launchctl"
HCSTUB="$K9B/hc"   # a Herdr CLI that confirms the terminal id as live (a stale id is not herdr)
cat > "$HCSTUB" <<'STUB'
#!/bin/sh
if [ "$1" = "get" ]; then
  printf '%s\n' '{"state":"live","labels":{"herdr.space":"spK9B1"}}'
  exit 0
fi
exit 0
STUB
chmod +x "$HCSTUB"
# Since rtc 1.19.0 the kit opens a Herdr tab whenever `hc` is installed and answers. A "plain" case
# means NO Herdr: drivers without hc on a system-only PATH (the real hc must not be reachable either,
# or the kit would probe the live Herdr server).
NOHC="$K9B/drivers-nohc"; mkdir -p "$NOHC"
for d in osascript open launchctl; do cp "$DRIVERS/$d" "$NOHC/$d"; done
NOHC_PATH="$NOHC:/usr/bin:/bin:/usr/sbin:/sbin"
[ -z "$(PATH="$NOHC_PATH" command -v hc)" ]; check $? "planted: no hc reachable on the no-Herdr PATH"

k9b_open() { # k9b_open <name> <cwd> [herdr] — no --verify, so the script opens then exits 0
  CASE_NAME=$1; CASE_CWD=$2; CASE_MODE=${3:-plain}
  CASE_SINK="$K9B/sink-$CASE_NAME.jsonl"; rm -f "$CASE_SINK"
  if [ "$CASE_MODE" = herdr ]; then
    CASE_OUT=$( cd "$CASE_CWD" && env -u CLAUDE_CODE_ENTRYPOINT -u TERM_PROGRAM \
      HC_TERMINAL_ID=t1 SPAWN_HC_BIN="$HCSTUB" \
      PATH="$DRIVERS:$PATH" SPAWN_SINK="$CASE_SINK" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
      bash "$SCRIPT" --command "sudo true" --label "k9b $CASE_NAME" 2>&1 )
  else
    CASE_OUT=$( cd "$CASE_CWD" && env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM -u SPAWN_HC_BIN \
      PATH="$NOHC_PATH" SPAWN_SINK="$CASE_SINK" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
      bash "$SCRIPT" --command "sudo true" --label "k9b $CASE_NAME" 2>&1 )
  fi
  CASE_RC=$?
}
sink_lines() { if [ -f "$CASE_SINK" ]; then wc -l < "$CASE_SINK" | tr -d ' '; else echo 0; fi; }
sink_has()   { [ -f "$CASE_SINK" ] && grep -qF -- "$1" "$CASE_SINK"; }

echo "== K9b: a stub-Herdr env opens ONE herdr sink line; cwd and snippet round-trip =="
SPACES="$K9B/real dir with spaces"; mkdir -p "$SPACES"
ALIAS="$K9B/aliased"; ln -s "$SPACES" "$ALIAS"
k9b_open herdr "$ALIAS" herdr
[ "$CASE_RC" = 0 ]; check $? "exits 0 after opening ($(printf '%s' "$CASE_OUT" | tail -1))"
[ "$(sink_lines)" = 1 ]; check $? "exactly one spawn-kit sink record"
sink_has '"surface": "herdr"'; check $? "stub-Herdr env -> one herdr sink line"
sink_has "\"cwd\": \"$SPACES\""; check $? "the cwd round-trips: physical path, spaces kept, not the symlink spelling"
sink_has 'herdr.space'; check $? "the kit builds the hc tab label in its command"
sink_has '=== Claude needs your password to k9b herdr ==='; check $? "the banner is unchanged"
sink_has 'sudo true'; check $? "the pre-entered sudo line is in argv"
[ ! -s "$DLOG" ]; check $? "no real driver (osascript/open/hc) was called"

echo "== K9b: a plain env (Herdr not installed) opens ONE terminal sink line =="
k9b_open plain "$K9B" plain
[ "$CASE_RC" = 0 ]; check $? "exits 0 after opening"
[ "$(sink_lines)" = 1 ]; check $? "exactly one spawn-kit sink record"
sink_has '"surface": "terminal"'; check $? "plain env -> one terminal sink line (Terminal.app driver)"
sink_has 'tell application'; check $? "the kit builds the AppleScript Terminal driver"
sink_has 'sudo true'; check $? "the pre-entered sudo line is in argv"
[ ! -s "$DLOG" ]; check $? "no real driver was called"

echo "== a Claude Desktop parent still opens a TERMINAL, never a claude:// draft =="
# The kit's auto surface would pick 'desktop' for CLAUDE_CODE_ENTRYPOINT=claude-desktop-3p and
# open a prefilled Desktop draft, which cannot take a sudo password. The script's identity scrub
# (env -u CLAUDE_CODE_ENTRYPOINT before the kit call) is what keeps it on Terminal: pin it here.
CASE_SINK="$K9B/sink-desktop.jsonl"; rm -f "$CASE_SINK"
CASE_OUT=$( cd "$K9B" && env -u HC_TERMINAL_ID -u TERM_PROGRAM -u SPAWN_HC_BIN \
  CLAUDE_CODE_ENTRYPOINT=claude-desktop-3p \
  PATH="$NOHC_PATH" SPAWN_SINK="$CASE_SINK" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
  bash "$SCRIPT" --command "sudo true" --label "k9b desktop" 2>&1 ); CASE_RC=$?
[ "$CASE_RC" = 0 ]; check $? "exits 0 after opening ($(printf '%s' "$CASE_OUT" | tail -1))"
[ "$(sink_lines)" = 1 ]; check $? "exactly one spawn-kit sink record"
sink_has '"surface": "terminal"'; check $? "Desktop parent -> one terminal sink line"
if sink_has '"surface": "desktop"'; then check 1 "no Desktop draft (it cannot type a password)"; else check 0 "no Desktop draft (it cannot type a password)"; fi
[ ! -s "$DLOG" ]; check $? "no real driver was called"

echo "== K9b: a satisfied --verify never reaches the kit =="
SINK_A="$K9B/sink-already.jsonl"; rm -f "$SINK_A"
OUT=$( env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM \
  PATH="$DRIVERS:$PATH" SPAWN_SINK="$SINK_A" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
  bash "$SCRIPT" --command "sudo false" --verify "true" --label "k9b satisfied" 2>&1 ); rc=$?
[ "$rc" = 0 ]; check $? "satisfied --verify still exits 0"
case "$OUT" in *ALREADY_SATISFIED*) check 0 "announces ALREADY_SATISFIED";; *) check 1 "announces ALREADY_SATISFIED ($OUT)";; esac
[ ! -f "$SINK_A" ]; check $? "no kit sink record: the fence was never reached (already-satisfied stays first)"
[ ! -s "$DLOG" ]; check $? "no real driver was called"

echo "== K9b: the --verify polling still reports the outcome =="
MARK="$K9B/mark"; ( sleep 2; touch "$MARK" ) &
( cd "$K9B" && env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM \
  PATH="$DRIVERS:$PATH" SPAWN_SINK="$K9B/sink-poll.jsonl" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" MARK="$MARK" \
  bash "$SCRIPT" --command "sudo true" --verify '[ -f "$MARK" ]' --timeout 20 ) > "$K9B/poll-out" 2>&1; rc=$?
wait
case "$(cat "$K9B/poll-out")" in
  *"VERIFIED after"*) r=0;; *) r=1;; esac; check $r "VERIFIED once the state holds (outcome, not assumption)"
[ "$rc" = 0 ]; check $? "a satisfied poll exits 0"
if grep -q "NOT_VERIFIED" "$K9B/poll-out"; then check 1 "and does not claim failure"; else check 0 "and does not claim failure"; fi

OUT=$( cd "$K9B" && env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM \
  PATH="$DRIVERS:$PATH" SPAWN_SINK="$K9B/sink-notverified.jsonl" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
  bash "$SCRIPT" --command "sudo true" --verify "false" --timeout 1 2>&1 ); rc=$?
[ "$rc" = 1 ]; check $? "a never-satisfied --verify exits 1 after the timeout"
case "$OUT" in *NOT_VERIFIED*) check 0 "says NOT_VERIFIED, not a silent success";; *) check 1 "says NOT_VERIFIED ($OUT)";; esac

echo "== a --verify containing a bare exit cannot kill the driver =="
# A port/LISTEN check is naturally written with exit. Evaluated in the driver's own shell, it
# ends the driver silently: no window, no verdict (free-agents hotfix2 fixed this once).
OUT=$( cd "$K9B" && env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM \
  PATH="$DRIVERS:$PATH" SPAWN_SINK="$K9B/sink-bare-exit.jsonl" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
  bash "$SCRIPT" --command "sudo true" --verify "exit 1" --timeout 1 2>&1 ); rc=$?
[ "$rc" = 1 ]; check $? "a bare-exit predicate still ends in rc 1 (rc=$rc)"
case "$OUT" in *NOT_VERIFIED*) check 0 "and the driver reports NOT_VERIFIED, not silence";; *) check 1 "and the driver reports NOT_VERIFIED, not silence (got: $OUT)";; esac
[ -s "$K9B/sink-bare-exit.jsonl" ]; check $? "the window was still requested"
OUT=$( env -u CLAUDE_CODE_ENTRYPOINT -u HC_TERMINAL_ID -u TERM_PROGRAM \
  PATH="$DRIVERS:$PATH" SPAWN_SINK="$K9B/sink-bare-exit0.jsonl" CLAUDE_CONFIG_DIR="$CFG" HOME="$HOME_T" \
  bash "$SCRIPT" --command "sudo false" --verify "exit 0" 2>&1 ); rc=$?
case "$OUT" in *ALREADY_SATISFIED*) check 0 "a bare 'exit 0' predicate counts as satisfied";; *) check 1 "a bare 'exit 0' predicate counts as satisfied (got: $OUT)";; esac

echo "== --help prints usage, exits 0, runs nothing =="
OUT="$(bash "$SCRIPT" --help 2>&1)"; rc=$?
[ "$rc" = 0 ]; check $? "--help exits 0 (rc=$rc)"
for w in --command --verify --timeout --label ALREADY_SATISFIED VERIFIED NOT_VERIFIED; do
  case "$OUT" in *"$w"*) check 0 "--help names $w";; *) check 1 "--help names $w";; esac
done
case "$OUT" in *"opening a window"*) check 1 "--help opens no window";; *) check 0 "--help opens no window";; esac
OUT="$(bash "$SCRIPT" -h 2>&1)"; rc=$?
[ "$rc" = 0 ]; check $? "-h is the same as --help"

echo "== K9b: the release gate re-checks the vendored kit against the rtc source =="
GATE="$HERE/../.rtc/pre-flight.sh"
[ -f "$GATE" ]; check $? ".rtc/pre-flight.sh exists"
grep -qF 'door-kit check --kit spawn --against' "$GATE"; check $? "the gate checks the spawn kit against the rtc source"
grep -q "RTC_ROOT" "$GATE"; check $? "the gate resolves RTC_ROOT"
grep -q "_comment_door_kit" "$HERE/../rtc-ship.json"; check $? "rtc-ship.json documents the door-kit gate"
# Self-discover the run-to-completion checkout exactly as the gate does (never a
# pinned path): worktrees share the main checkout's .git, so the sibling checkout
# is two dirnames up from the common git dir.
RTC_ROOT="${RTC_ROOT:-}"
if [ -z "$RTC_ROOT" ]; then
  _common="$(git -C "$HERE/.." rev-parse --path-format=absolute --git-common-dir 2>/dev/null || true)"
  if [ -n "$_common" ] && [ "$(basename "$_common")" = ".git" ]; then
    RTC_ROOT="$(dirname "$(dirname "$_common")")/run-to-completion"
  fi
fi
if [ -n "$RTC_ROOT" ] && [ -x "$RTC_ROOT/bin/door-kit" ]; then
  OUT=$( cd "$HERE/.." && RTC_ROOT="$RTC_ROOT" bash "$GATE" 2>&1 ); rc=$?
  [ "$rc" = 0 ]; check $? "the gate passes with the rtc source present"
  OUT=$( cd "$HERE/.." && RTC_ROOT="$K9B/no-such-rtc" bash "$GATE" 2>&1 ); rc=$?
  if [ "$rc" != 0 ]; then check 0 "a missing rtc source FAILS the gate (never skips)"; else check 1 "a missing rtc source FAILS the gate (it skipped)"; fi
  case "$OUT" in *unavailable*) check 0 "and says the source is unavailable";; *) check 1 "and says why ($OUT)";; esac
else
  echo "  skip: run-to-completion checkout not at $RTC_ROOT (set RTC_ROOT to enable the gate cases)"
fi
[ -x "$HERE/../lib/spawn/spawn.sh" ]; check $? "lib/spawn/spawn.sh is vendored"
[ -f "$HERE/../lib/spawn/door-kit.json" ]; check $? "the kit carries its door-kit manifest"

# Review 2026-12-14 (driver, from the independent validator): `if ! cmd; then
# _rc=$?` captures 0 — ! inverts the status — so the gate used to print FAILED
# and exit 0, shipping a release with a hand-edited kit. A failing door-kit rc
# must propagate as the gate's exit; a fake RTC_ROOT whose door-kit exits 3
# makes that observable without touching the vendored kit.
echo "== K9b review: a failing door-kit rc propagates out of the gate =="
FK="$(mktemp -d)"; mkdir -p "$FK/bin"
printf '#!/bin/sh\necho "fake door-kit" >&2\nexit 3\n' > "$FK/bin/door-kit"; chmod +x "$FK/bin/door-kit"
OUT=$( cd "$HERE/.." && RTC_ROOT="$FK" bash "$GATE" 2>&1 ); rc=$?
[ "$rc" = 3 ]; check $? "door-kit exit 3 propagates as the gate exit (got rc=$rc)"
case "$OUT" in *FAILED*) check 0 "and reports FAILED";; *) check 1 "and reports FAILED ($OUT)";; esac
rm -rf "$FK"

# M2 QC 2026-12-14: the kit child env must be scrubbed of the parent session's identity.
# Behavioral proof: a fake plugin root (CLAUDE_PLUGIN_ROOT) whose lib/spawn/spawn.sh dumps
# its own env, with identity vars planted in the caller's env.
echo "== M2 QC: the kit child env is scrubbed of the parent session identity =="
FK2="$(mktemp -d)"; mkdir -p "$FK2/lib/spawn"
cat > "$FK2/lib/spawn/spawn.sh" <<'STUB'
#!/bin/sh
env > "$ENVDUMP"
exit 0
STUB
chmod +x "$FK2/lib/spawn/spawn.sh"
ENVDUMP="$FK2/env.dump" CLAUDECODE=1 CLAUDE_PID=4242 CLAUDE_CODE_SESSION_ID=parent \
CLAUDE_CODE_ENTRYPOINT=cli CLAUDE_ENV_FILE=/tmp/x CLAUDE_PROJECT_DIR=/x \
CLAUDE_PLUGIN_ROOT="$FK2" bash "$SCRIPT" --command "true" --verify "false" --timeout 1 --label "env scrub" > /dev/null 2>&1; rc=$?
[ -f "$FK2/env.dump" ]; check $? "the fake kit ran and dumped its env (script rc=$rc, NOT_VERIFIED expected)"
for v in CLAUDECODE CLAUDE_PID CLAUDE_CODE_SESSION_ID CLAUDE_CODE_ENTRYPOINT CLAUDE_ENV_FILE CLAUDE_PROJECT_DIR; do
  if grep -q "^$v=" "$FK2/env.dump" 2>/dev/null; then check 1 "$v leaked to the kit child env"; else check 0 "$v scrubbed from the kit child env"; fi
done
rm -rf "$FK2"

[ "$fail" = 0 ] && echo "ALL PASS" || { echo "FAILURES"; exit 1; }
