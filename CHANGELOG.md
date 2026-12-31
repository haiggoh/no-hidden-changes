# Changelog

## [2.3.5] — 2026-12-31 — setsid explained where it appears

### Docs — setsid explained where it is mentioned
- `tests/test_hook.sh` mentions `setsid`. Its comment now says in place that the `setsid` command is
  Linux-only (macOS ships none), so the test cannot portably start the hook in its own process group, and
  names the portable route on both systems: `perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV'`. Comment only;
  no behaviour change.

### Changed — vendored spawn kit updated to run-to-completion 1.21.1
- `lib/spawn/` is re-vendored from run-to-completion 1.21.1 (it was 1.19.1), so the ship gate's
  `door-kit check --kit spawn` passes again. It picks up rtc's fix where an empty osascript stderr could
  end the kit early without a word (fb30265).

## [2.3.4] — 2026-12-20 — chore: spawn kit re-vendored to rtc 1.19.1

### Changed — vendored spawn kit updated to run-to-completion 1.19.1
- `lib/spawn/` is re-vendored from run-to-completion 1.19.1 (it was 1.17.7), so `door-kit check --kit spawn
  --against <rtc>` passes again.
- What a user sees: a macOS Automation denial (-1743) when opening a Terminal window now says what it is and
  how to fix it (System Settings > Privacy & Security > Automation, naming the app), and the kit reports
  `FAILED terminal automation-denied` instead of `osascript-failed` (rtc 1.17.10). With Herdr installed, the
  kit opens a Herdr tab whenever Herdr is available (rtc 1.19.0).

## [2.3.3] — 2026-12-15 — sudo-in-terminal --help and subshell --verify

### Fixed — `scripts/sudo-in-terminal.sh`

- `--help` (and `-h`) now prints the usage, every flag, the four verdict lines
  (`ALREADY_SATISFIED`, `VERIFIED`, `NOT_VERIFIED`, `OPENED`) and `SPAWN_SINK`, then
  exits 0 without opening a window. Before, it was rejected as an unknown argument.
- `--verify` runs in a subshell. A predicate written with `exit`, such as a port check
  loop, used to end the driver itself, silently: no window and no verdict. Now it only
  ends the test, and the driver reports `VERIFIED` or `NOT_VERIFIED` as usual. Found by
  free-agents' `tests/test_sudo_in_terminal.sh`, which drives the deployed copy.
- `tests/test_sudo_in_terminal.sh`: 12 new checks, red before the fix. Removing the
  subshell from the first check turns the bare-`exit` checks red again.

## [2.3.2] — 2026-12-15 — Desktop sudo pinned to Terminal; spawn kit 1.17.7

### Tested — a Claude Desktop parent opens a Terminal for sudo, never a Desktop draft

- From a Claude Desktop session, the spawn kit's `auto` surface would pick a `claude://`
  draft, which cannot take a sudo password. `scripts/sudo-in-terminal.sh` stays on Terminal
  only because its identity scrub removes `CLAUDE_CODE_ENTRYPOINT` before the kit call, and
  nothing pinned that. `tests/test_sudo_in_terminal.sh` now runs the helper with
  `CLAUDE_CODE_ENTRYPOINT=claude-desktop-3p` behind the kit's sink and faked drivers, and
  asserts one terminal record and no desktop record. Removing the scrub flag turns both
  checks red.

### Changed — spawn kit re-vendored from run-to-completion 1.17.7

- The release gate flagged the 1.17.5 copy stale. New in the kit: the window opens in the
  parent's own terminal app (`TERM_PROGRAM` = Apple Terminal, iTerm2 or WezTerm); any other
  value falls back to Terminal.app and says so. `portable/` rebuilt.

## [2.3.1] — 2026-12-14 — M2 QC fix: identity scrub before the kit call + kit re-vendor

### Fixed — the spawned window no longer inherits the parent session's identity (M2 cross-repo QC, 2026-12-14)

- `scripts/sudo-in-terminal.sh` handed the caller's full environment to the vendored spawn
  kit, so a window opened from a running Claude Code session inherited its identity vars
  (`CLAUDECODE`, `CLAUDE_CODE_SESSION_ID`, ...). The kit call now runs under `env -u` with
  the plan-wide 11-var set, matching the other openers. Behavioral test: a fake plugin
  root whose kit stub dumps its own env proves none of the planted vars reach the child.
- `lib/spawn` re-vendored from run-to-completion 1.17.5 (the release gate correctly flagged
  the 1.17.4 copy stale); `portable/` rebuilt. Suites ALL PASS.

## [2.3.0] — 2026-12-14 — native-surface spawning via the vendored spawn kit (K9b)

### Added — sudo-in-terminal.sh opens its window on the caller's own surface

- `scripts/sudo-in-terminal.sh` now opens its Terminal window through the vendored
  spawn kit (`lib/spawn/spawn.sh open --surface auto`, vendored from run-to-completion
  1.17.4 via door-kit, never hand-edited) instead of a hand-written osascript: a Herdr
  tab when the parent is a Herdr tab, Terminal otherwise. The banner, the pre-entered
  sudo line and the `--verify` polling are unchanged (pinned by the sudo suite).
- The release gate (`.rtc/pre-flight.sh`) re-checks the kit's manifest checksums AND
  staleness against the rtc source (`door-kit check --kit spawn --against "$RTC_ROOT" .`):
  exit 1 hand-edited/missing, 3 stale, 4 rtc source unavailable all FAIL the release;
  a missing kit manifest is a hard FAIL, never a skip. `portable/` carries `lib/spawn`
  and is gate-checked fresh (`build-portable.py --check`).

### Fixed — the ship gate propagates a failing door-kit rc (review 2026-12-14)

- The gate ran `if ! door-kit check …; then _rc=$?` — the inverting `!` makes `$?` 0 there,
  so a hand-edited or stale kit printed FAILED and still exited 0. Captured with
  `|| _dk_rc=$?` instead; the gate now exits with door-kit's rc.
  `tests/test_sudo_in_terminal.sh` gains a fake-RTC_ROOT case (door-kit exits 3) proving
  propagation: red before (gate exited 0), green after (exits 3).

### Verification

- `bash tests/test_hook.sh` PASS=59 FAIL=0; `bash tests/test_sudo_in_terminal.sh` ALL PASS
  (incl. the new rc-propagation case); `sh tests/test_doors.sh` floor green;
  `.rtc/pre-flight.sh` exits 0 with the rtc source present.
- Independent validator dispatch (out-of-family) reviewed the diff; every finding was
  checked against the real code and fixed red-first before this release.

## [2.2.1] — 2026-12-12 — base-floor fix: machine-key hash falls back to perl when cksum is absent; shell_floor 3.2 declared with door tests

### Fixed — empty machine key on an untouched Mac (floor rollout Task 7, READY instance)

- `cksum` is not part of base macOS (it comes with the Command Line Tools), so on a Mac
  without CLT the host-key hash silently produced an EMPTY key and the hook wrote
  `global-reconciled-` markers. `_nhc_hash` now uses `cksum` when present (marker keys
  unchanged on CLT machines, so no re-arm for existing installs) and falls back to `perl`'s
  core `Digest::MD5` (perl ships with base macOS); if neither hasher exists the hook prints
  ONE reason instead of writing an empty key.
- `tests/test_hook.sh` Case K pins both branches (32-hex md5 key with a non-executable
  `cksum` stub on PATH; decimal cksum key when cksum exists). Suite 58/0.
- `tests/test_doors.sh` (new) probes the SessionStart hook at the base floor
  (`floor-sandbox.sh macos`) and asserts the host-key seam prints a non-empty key there —
  RED before the fix (empty key), green after. Runs under `sh` and `/bin/bash` 3.2.
- `rtc-ship.json` declares `shell_floor` 3.2 with the door tests as the floor test command
  (the repo is pure shell; no python floor). Gate: `--test-only` EXIT:0 — hook suite 58/0,
  sudo suite, pytest 10/10, shell floor (bash 3.2) pass.
- README gains "Requirements and floor".

## [2.2.0] — 2026-12-10 — obs 0213: removing a tool-created artifact needs its producer stopped or watched

### Added — removing a tool-created artifact is unfinished until its producer is dealt with

- obs 0213: `SKILL.md` § "Editing or removing a file safely" gains the trigger bullet — "Tool-made artifact removed? Name producer; stop or watch; record." The full rule (stop the producer's config or install a notice-only watch for reappearance via the measure-twice rules, record which, and report an unknown/unwatched removal as "fixed once, may recur") lives in `references/editing-files-safely.md`, linked from that section.
- `tests/test_skill_text.py` pins the trigger line AND the imperative bullet in SKILL.md, the detail-file link scoped to that section, the producer / stop / watch / report phrases in the detail file, and the 1500-word SKILL.md body budget. Mutation-checked: deleting each pinned phrase turns its test RED on the assertion.
- SKILL.md body 1498/1500 words; `portable/` regenerated with `scripts/build-portable.py`.
- Suite: hook 56/56 PASS, sudo ALL PASS, pytest 10/10 (7 baseline + 3 new).

## [2.1.5] — 2026-11-29

### Changed — SKILL.md back within check-code's 1500-word budget (was 3658; now 1493)

The imperative rules stay in `skills/no-hidden-changes/SKILL.md`; reasoning, worked examples and
incident history moved **verbatim** into `skills/no-hidden-changes/references/` (nothing deleted).
Each section that lost detail keeps its rules as one-liners plus a `Detail:` pointer:

| Section in SKILL.md | Detail now in |
|---|---|
| The rule is symmetric: stale state lies too (the explanation) | `references/stale-state.md` |
| Publishing a change: bump the version (the rationale) | `references/version-control-history.md` |
| Survey before you build, and document what you install | `references/automation-survey-and-records.md` |
| Edit the source, not the derived copy (why, the measured incident, finding the writer, the plugin-testing recipe, generated files) | `references/derived-copies.md` |
| Keep history honest: branch, stage by path, never rewrite (all six paragraphs, incl. the broken-release tag EXCEPTION) | `references/version-control-history.md` |
| Editing a file: make it recoverable first, and keep its mode | `references/editing-files-safely.md` |
| When the native path needs a human (the `sudo-in-terminal.sh` walkthrough and example) + Canonical anti-pattern | `references/native-paths.md` |
| Reconcile with the user's existing guidance (the whole first-run procedure: triage, surfacing, persisting, markers, snooze, automation census) | `references/first-run-reconciliation.md` |

- Verified by a conservation check: every original paragraph is present verbatim in SKILL.md or
  in exactly one reference; every backticked token, `ENV_NAME` and `--flag` survives; the
  frontmatter `description` is byte-identical.
- An independent review by a non-Anthropic model asked whether SKILL.md alone still lets an agent
  apply every rule; the 11 rules it found reachable only from references are now stated in
  SKILL.md (e.g. remove a dev marketplace when done; a leaked secret needs rotation, not a
  `.gitignore` edit; the tag-move exception is the only one; reconcile reactively, not only on
  first run).
- `scripts/build-portable.py` copies the references into `portable/`; `tests/test_portable.py`
  fails if any `skills/*/references/*.md` is missing there.

## [2.1.4] — 2026-11-26

### Changed — merge, don't rebase, a published branch (plan 2026-11-26-merge-not-rebase-published-branches)

- The "Never force-push or move a published tag unasked" paragraph now states the merge
  alternative explicitly: when a pushed branch needs another branch's work, merge it in
  (a merge only appends); rebase only a branch that was never pushed, or one whose
  rewritten copy is never pushed back.

## [2.1.3] — 2026-11-15

### Added — Phase 3 Wave A: committed portable package (COORDINATION C1/C2)

- New `scripts/build-portable.py` (stdlib, `--help`/`--check`/`--zip`) generates the
  committed `portable/` package: same-name manifest, the skill, and the hook + script
  closures — every `${CLAUDE_PLUGIN_ROOT}` reference already package-relative, so no
  transforms. Emits `portable/PORTABLE-BUILD.json` (haiggoh-portable-build/1) and a
  deterministic `dist/no-hidden-changes-portable.zip` (manifest at zip root, gitignored).
- `tests/test_portable.py` pins freshness, same-name manifest, no `bin/`, closure
  completeness (host skill + hook-script refs must exist in portable/), the C2 schema,
  and the zip shape. Code files are scanned for literal `../` escapes; guidance markdown
  may QUOTE `../` paths (the skill documents that `../shared` fails) and is checked via
  its `${...}` references instead.
- The strict-YAML glob covers `portable/skills/*/SKILL.md` too.
- Wave-A re-derivation: the plan's "snooze date" candidate is already resolved (markers
  are epoch-gated since 2.0.0; the stamped date is display-only), and the tag-move
  exception is explicitly scoped — both recorded, no code change needed.

All notable changes to the `no-hidden-changes` plugin are documented here. Entries before 1.7.0 are
reconstructed from the git history rather than written at the time.

## [2.1.2] — 2026-10-31

### Changed
- The plugin description (plugin.json, and the marketplace listing it feeds) is rewritten to describe
  the plugin's full current capabilities.

## [2.1.1] — 2026-10-31 — 👁️: the credit-moment mark on the rule's surfaces

- The repo's GitHub About emoji (👁️) now leads what the user and model read at the plugin's credit
  moments (plan 2026-10-28, §Wave 3 Task 9): the SessionStart nudge's first token, the SNOOZED
  status banner, a ≤3-line Branding section in the SKILL.md, the plugin.json description, and the
  README h1.
- The FIRST-RUN greeting banner keeps 👋 **by user decision 2026-10-31**: the hand is the friendly
  "hi, this plugin is here and would like a quick check" — 👁️ is the mark for the plugin acting on
  the rule (finding violations). Different moments, different glyphs.
- tests/test_hook.sh: exact-prefix pins for the nudge, both banners, each with its own glyph.

## [2.1.0] — 2026-10-30

### Added — recoverable-edit and file-mode rules now live in the skill

- **Back up before editing uncommitted work**: `git status --porcelain <path>` first; any output
  means take a timestamped copy or commit by path, then edit. Tracked is not recoverable.
- **Preserve file permissions when rewriting**: redirect-and-move recreates the file at the default
  umask (a `600` secrets file becomes `644`); edit in place, or capture and restore the mode.

Both were previously carried only in a user's private global CLAUDE.md, so a machine without that
copy had no such rule. Skill text only: no hook or triage-epoch change, so no banner re-arm.

## [2.0.0] — 2026-10-27

### Changed — the reconciliation re-arms only on a rule change (was: almost daily)

Measured diagnosis of "the banner keeps coming back": three re-arm triggers were firing
on ordinary work, none of them a semantic change to the rule. All removed; the triage is
now global, once per machine, and re-arms ONLY when the triage epoch
(`RECON_RULES_VERSION`) advances.

- **The installed-automation surfaces fingerprint is gone** (the near-daily rearm).
  It hashed `~/.claude/scripts` — a workspace that sessions write helper scripts into
  almost every day (measured: six files changed in one day) — plus the `"command"`
  entries of the settings files, and any change re-armed the global banner. Its own
  comment claimed to hash "stable, user-controllable surfaces"; `~/.claude/scripts` is
  a workspace, not a stable surface. The census still runs as part of every
  epoch-triggered pass; ongoing coverage is the document-at-install duty.
- **No per-project pass.** The `proj_<key>` marker, its prompt, banner and snooze are
  removed — every new cwd used to get its own triage request. The global pass already
  triages "the global guidance AND this project". Existing `proj_*` files on disk are
  inert leftovers and are never read or written again.
- **The marker key no longer derives from `$(hostname)`**, which on macOS is
  network-dependent (DHCP search domains attach and detach; measured: two host-key
  generations born three hours apart) — every hostname flap re-armed the banner as a
  "first session on this machine". The key is now the stable IOPlatformUUID. The
  legacy hostname-keyed marker is still ACCEPTED, so upgrading from 1.x does not
  re-arm an already-reconciled install.
- **The snooze is epoch-only** (and global-only): nothing expires it except the epoch.
  The legacy three-field snooze format still parses.
- The SessionStart prompt no longer instructs writing `proj_` / `surfaces` markers.
- `reconcile-check.sh` now supports `--help` and rejects unknown arguments.

## [1.7.4] — 2026-10-26

### Added — the split test beside "Work on a feature branch"

- The branch-per-topic rule now states the DECISION PROCEDURE for where one topic ends and
  the next begins: if one set of changes were rejected, should the other still be mergeable?
  Yes ⇒ separate work, separate branches. And a tree already holding mixed work stays on a
  named checkpoint branch (never the default) until the reconstruction into topics is
  verified, so nothing is stranded mid-split. (Batch C of the 2026-10-25 playbook plan —
  skill-body addition only.)

## [1.7.3] — 2026-10-24

### Added — the recipes beside the "edit the source" rule

"Edit the source, not the derived copy" now carries the two recipes whose absence is what sends sessions
into the cache: how to test a plugin change without touching it (`claude --plugin-dir <checkout>`; the
local-marketplace trap where a relative-path source is COPIED and `plugin update` exits 0 copying nothing
until the version is bumped; verify through an observable change), and how to tell that a file is
GENERATED (under `$TMPDIR` / a cache, port or pid in its name, gitignored) so the fix goes into the writer
and its test. Moved here from the author's notes. No behaviour change.

## [1.7.2] — 2026-10-14

### Changed — an exception to the immutable-tag rule: a tag on a BROKEN release moves

The "never move a published tag" rule gains its failsafe (user rule, 2026-10-14): when the
TAGGED COMMIT's own version surfaces disagree — manifest vs CHANGELOG vs docs, e.g. a
conflict-marker manifest shipped by a rebase staging slip — the release is invisible to
version-keyed installers (they fetch the HEAD manifest, read garbage, and fall back to the
old version), and keeping the tag hides the fix behind a version that can never install.
In that one case: fix the commit, move the tag onto it, and say plainly that the tag moved.
The bar is version inconsistency inside the tagged commit itself; an ordinary post-tag
mistake still fixes forward. Measured: free-agents v0.33.0 tagged on a merge carrying a
conflict-marker manifest; with the user's okay the tag was deleted and re-pushed at the
corrected commit.

## [1.7.1] — 2026-10-05

### Added — a "deferred" (snooze) state for the first-run reconciliation pass

The reconciliation hook previously had only two states: **not yet reconciled** (re-offers every session)
and **reconciled** (marker written, stays done). This created an unbounded nag when the user legitimately
wanted to defer the pass — dismissing the offer wrote the marker, which silently hid the unfinished
census, while declining to write it meant the banner reappeared every session (and after every `/clear`).

- **New snooze marker files:** `global-snoozed-<host>` and `proj_snoozed_<key>` written by the skill
  when the user dismisses the offer. They record the epoch, surfaces fingerprint (global only), and
  date — a deferred state distinct from "completed".
- **Re-arm logic:** the hook now checks the snooze marker first. A snooze is **valid** (suppresses the
  banner) when the stamped epoch equals the current `RECON_RULES_VERSION` AND (for global) the
  surfaces fingerprint still matches. If the epoch advances OR (global) the automation set changes,
  the snooze expires and the pass re-arms honestly — never silently.
- **Banner while snoozed:** a quiet one-line banner ("census deferred since <date>") replaces the
  full offer, so a deferred pass is **visible, never hidden** — satisfying the plugin's own rule
  against silent state.
- **Skill update:** the skill's reconciliation instructions now document the snooze path — dismissal
  writes the snooze marker instead of the completed marker, and the offer returns only when something
  actually changed.

### Testing

`tests/test_hook.sh` **39 → 48** checks: six new cases covering the snooze/deferred logic:
- Global snooze with matching epoch+surfaces → banner says "deferred", no reconciliation prompt
- Global snooze with stale epoch → re-arms reconciliation
- Global snooze with changed surfaces fingerprint → re-arms reconciliation
- Project snooze with matching epoch → banner says "deferred", no project prompt
- Project snooze with stale epoch → re-arms project reconciliation
All cases mutation-tested by toggling epoch/surfaces and confirming the expected transition.

## [1.7.0] — 2026-09-23

### Added — an ignore rule by EXACT NAME is a hidden change waiting to happen

The plugin already covered branching, staging by path, and never rewriting published history. It said
nothing about the adjacent case where the *absence* of a rule publishes something.

- **New guidance in the skill's "Keep history honest" section and in the SessionStart nudge:** a repo
  that ignores its private overlay by a literal path (`config/config.local.sh`) rather than a pattern
  (`config/*.local.*`) leaves every *later* private file of the same kind publishable by default. This
  is the costly direction of a hidden change — the repo *looks* configured for privacy, and the next
  commit quietly publishes.
- **The check:** run `git check-ignore -v <path>` before the **first** commit of any new private file.
  It prints the rule that matched, so **no output is the warning**. Prefer widening the pattern to
  adding names one at a time.
- Notes explicitly that the remedy afterwards is not a `.gitignore` edit: a published secret needs
  rotation and removal, which is precisely what a force-push does not accomplish — tying this back to
  the existing force-push guidance rather than leaving it as an isolated tip.
- `README.md` gains the fourth reflex-variant bullet, and its "three variants … 1.6.0 puts them" line
  is now version-free, since a prose version number in a README rots with the next release.

### Unchanged on purpose

`RECON_RULES_VERSION` stays at `2`. It gates the one-time *reconciliation pass*, not nudge content —
adding a rule to the nudge does not require every machine to re-run the census. Same precedent as
1.6.0, which added three rules without touching it.

### Testing

`tests/test_hook.sh` 35 → **39** checks: three nudge-content probes (`EXACT NAME`, `check-ignore`,
`no output is the warning`) plus a literal-backtick assertion on the new `` `git check-ignore -v
<path>` `` code span, since prose passed through a double-quoted shell string silently loses a span
while still exiting 0. Each of the three content probes was **mutation-tested** — the nudge wording was
weakened deliberately and each check confirmed to fail, then restored. The stored nudge was also
re-read from disk to confirm the backticks survived and no literal `\u` escape leaked.

## [1.6.0]

Derived-copy edits and history rewrites recognised as hidden changes: edit the source not the installed
cache, branch and stage by path, never force-push or move a published tag.

## [1.4.1] – [1.4.3]

Downstream banner-ordering done-flag; bounded stdin read so a never-closing caller cannot stall
startup; sorted surfaces-fingerprint inputs before hashing.

## [1.x] earlier

The core rule and skill, the first-run reconciliation pass, the read-only automation census, the
per-host marker and the surfaces-hash backstop.
