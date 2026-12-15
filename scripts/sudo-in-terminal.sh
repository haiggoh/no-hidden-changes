#!/opt/homebrew/bin/bash
# Runs a command needing an interactive password in a REAL Terminal window, then
# waits for it to take effect.
#
#   sudo-in-terminal.sh --command "<cmd>" [--verify "<shell test>"]
#                       [--timeout SECONDS] [--label "what this does"]
#
# Why this exists: sudo needs a TTY to prompt for a password. Claude Code's Bash
# tool has none, and neither does the `!` prefix — both fail with "a terminal is
# required to read the password". Activating Privileges does NOT help: it grants
# admin group membership, but sudo still wants the password. Previously the only
# option was to ask the user to retype the line somewhere else.
#
# Instead this opens a REAL window with the command already entered and running, so
# the user only types their password and presses return. With --verify it then
# polls for the OUTCOME rather than reporting success just because a window
# opened — a cancelled or mistyped prompt must not look like it worked.
#
# The window is opened by the vendored spawn kit (lib/spawn/spawn.sh, plan
# 2026-12-12-native-surface-spawning): `open --surface auto` opens on the same
# surface as the caller — a Herdr tab when the terminal id is live, Terminal
# otherwise — and owns the AppleScript and its quoting. The banner, the
# pre-entered sudo line and the --verify polling below are unchanged.
#
# Example:
#   sudo-in-terminal.sh \
#     --command "sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" \
#     --verify  '[ "$(xcode-select -p)" = "/Applications/Xcode.app/Contents/Developer" ]' \
#     --label   "point xcode-select at full Xcode"
set -uo pipefail

COMMAND=""
VERIFY=""
TIMEOUT=300
LABEL=""

usage() {
	cat <<'USAGE'
sudo-in-terminal.sh — run a command that needs a password in a REAL window, then
confirm by outcome that it worked.

usage: sudo-in-terminal.sh --command "<cmd>" [--verify "<shell test>"]
                           [--timeout SECONDS] [--label "what this does"]
  --command   the line to pre-enter in the window (required)
  --verify    a shell test that passes only once the change took effect; evaluated
              in a subshell, so a predicate may use exit
  --timeout   seconds to wait for --verify (default 300)
  --label     what the command does, shown in the window banner
  -h, --help  print this help and exit 0

verdict lines:
  ALREADY_SATISFIED  --verify held before anything ran: no window opened (exit 0)
  VERIFIED           --verify held after the window opened (exit 0)
  NOT_VERIFIED       --verify still failed at the timeout (exit 1)
  OPENED             no --verify given: the window opened, completion unknown (exit 0)
env: SPAWN_SINK (test fence of the vendored spawn kit: record, open nothing)
USAGE
}

while [ $# -gt 0 ]; do
	case "$1" in
		-h|--help) usage; exit 0 ;;
		--command) COMMAND="${2:-}"; shift 2 ;;
		--verify)  VERIFY="${2:-}";  shift 2 ;;
		--timeout) TIMEOUT="${2:-300}"; shift 2 ;;
		--label)   LABEL="${2:-}";   shift 2 ;;
		*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
done

if [ -z "$COMMAND" ]; then
	echo "error: --command is required" >&2
	exit 2
fi

# If the desired state already holds, do not interrupt the user at all.
# The predicate runs in a SUBSHELL: a check written with exit (a port/LISTEN loop) must
# end the test, never this driver.
if [ -n "$VERIFY" ] && ( eval "$VERIFY" ) >/dev/null 2>&1; then
	echo "ALREADY_SATISFIED: nothing to do"
	exit 0
fi

# The vendored spawn kit, resolved next to this script (never a hardcoded checkout
# path): scripts/ sits directly under the repo root, which carries lib/spawn/.
SELF_DIR=$(cd -P "$(dirname "$0")" 2>/dev/null && pwd -P)
PLUGIN_ROOT="${CLAUDE_PLUGIN_ROOT:-$(dirname "$SELF_DIR")}"
KIT="$PLUGIN_ROOT/lib/spawn/spawn.sh"
if [ ! -x "$KIT" ]; then
  echo "error: the vendored spawn kit is missing at $KIT — install lib/spawn next to this script (re-vendor with door-kit)" >&2
  exit 1
fi
# A physical, symlink-free cwd for the window (the kit resolves --cwd too; handing
# an opener an unresolved path is Do-not 3 of the spawning plan).
CWD=$(cd -P "$PWD" 2>/dev/null && pwd -P); [ -n "$CWD" ] || CWD="$HOME"

# echo a short explanation first so the window is self-describing rather than a
# bare password prompt appearing out of nowhere.
banner="Claude needs your password"
if [ -n "$LABEL" ]; then
  banner="$banner to $LABEL"
fi
FULL="clear; echo '=== $banner ==='; echo; $COMMAND"

# argv is handed to the kit, which shell-quotes each word: quotes and backslashes
# in the command cannot break out of the string literal.
# M2 QC 2026-12-14: scrub the parent session's identity (the plan-wide 11-var set) before
# the kit runs — a window opened from a running session must not inherit its identity.
echo "opening a window on the native surface with the command pre-entered…"
if ! OUT=$(env -u CLAUDECODE -u CLAUDE_PID -u CLAUDE_CODE_SESSION_ID -u CLAUDE_CODE_CHILD_SESSION \
           -u CLAUDE_CODE_ENTRYPOINT -u CLAUDE_PROJECT_DIR -u CLAUDE_ENV_FILE \
           -u CLAUDE_CODE_MESSAGING_SOCKET -u CLAUDE_CODE_MESSAGING_TOKEN \
           -u CLAUDE_CODE_CHILD_NOTES_DIR -u CLAUDE_CODE_SESSION_ATTENDED \
           "$KIT" open --surface auto --cwd "$CWD" --title "$banner" -- /bin/zsh -c "$FULL"); then
  printf '%s\n' "$OUT" >&2
  echo "error: could not open a window (see above)" >&2
  exit 1
fi
printf '%s\n' "$OUT"

if [ -z "$VERIFY" ]; then
	echo "OPENED: no --verify given, cannot confirm completion"
	exit 0
fi

echo "waiting up to ${TIMEOUT}s for the change to take effect…"
elapsed=0
while [ "$elapsed" -lt "$TIMEOUT" ]; do
	if ( eval "$VERIFY" ) >/dev/null 2>&1; then
		echo "VERIFIED after ${elapsed}s"
		exit 0
	fi
	sleep 2
	elapsed=$((elapsed + 2))
done

# Timeout is not proof of failure — the user may have walked away. Say which.
echo "NOT_VERIFIED: still not in the expected state after ${TIMEOUT}s" >&2
exit 1
