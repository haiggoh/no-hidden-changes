# 👁️ no-hidden-changes

A tiny Claude behavior rule: **prefer visible, honest, reversible changes over
hidden-state workarounds.** When a fix would move or hide state where a tool's own
UI can't show it — leaving a native menu empty or a dashboard lying — this steers
Claude to the discoverable, native path instead, or to flag the trade-off out loud.

It ships two ways: a one-click **Claude Code plugin** (a skill + a one-line
session nudge), and a copy-paste **Custom Instructions** block for Claude Desktop
and claude.ai (which have no plugin system).

## Why

The rule came from a real moment. To cut token cost, some MCP servers were
"parked" by moving them out of the `mcpServers` config key into a custom
`mcpServers_disabled` key. It worked — but the native `/mcp` menu then showed up
**empty**, which reads as deceptive or broken to anyone coming back later. The
honest alternative (keep them registered/visible, use the native per-session
disable) preserved the vanilla UX. Generalized, that lesson is this project:
don't make a tool's own UI lie about its state.

### The same shape shows up in code, not just config

Four variants are easy to commit by reflex, and the SessionStart nudge carries them —
the one surface every session sees, whatever model is driving it:

- **Editing a derived copy instead of its source.** An installed plugin cache, a symlinked live
  file, or a generated config works the moment you change it, then the next update overwrites it
  with no error and no version change. The fix silently reverts, is not version controlled, and
  cannot ship to anyone. (The installed copy can also be *older* than the repo, so it is worth
  confirming which one a change has to reach.)
- **Landing unrelated work as one lump on the default branch**, or switching the branch of a
  checkout that launchers and symlinks resolve through — that branch is effectively global state,
  so switching it changes which code the user runs, silently. `git add -A` belongs here too: it
  stages by *capture*, including the user's unsaved work.
- **Rewriting published history** — a force-push or a moved tag — so what a consumer already
  fetched no longer matches what exists. Fix forward as the next version instead; a rewrite does
  not even remove a leaked secret.

- **Ignoring a private file by EXACT NAME**, so the *next* private file of the same kind is
  publishable by default. The repo looks configured for privacy while the protection covers only the
  one path you named. Run `git check-ignore -v <path>` before the first commit of any new private
  file — no output is the warning — and widen the pattern rather than adding names one at a time.

These were added because a session committed straight to `main` across four repositories in one
sitting while the rule existed only in a memory file and in the system prompt for one class of
session. A rule that is not on the always-on surface gets missed.

## Install — Claude Code (one-click)

```
/plugin marketplace add haiggoh/get-haiggoh
/plugin install no-hidden-changes@haiggoh
```

> The `haiggoh` marketplace catalog is hosted in the
> [`get-haiggoh`](https://github.com/haiggoh/get-haiggoh) repo
> and lists several `haiggoh` plugins. Add the marketplace once from there, then install
> any of them by name — including this one. (This repo intentionally ships no
> `marketplace.json` of its own; a second catalog under the same `haiggoh` name would
> collide with the canonical one.)

You get:
- a `no-hidden-changes` **skill** (visible in `/skills`, zero token cost until
  invoked) carrying the full guidance, and
- a one-line **SessionStart hook** that reminds Claude the skill exists so it
  fires at the right moment.

The rule also covers three further cases: **stale state** — continuing to hide
something after it becomes valid is its own hidden change, so restore it (in the
spirit of the original intent) and say so; **version bumps** — shipping an
in-place change to a published/versioned artifact without bumping its version is a
silent swap, so bump `plugin.json` to keep the change visible and attributable; and
**durable automation** — before adding a hook/cron/agent, survey for one that already
does the job (a duplicate hides from every native view), and once you install one,
record it somewhere discoverable (undocumented automation is invisible automation).

**First-run reconciliation (Claude Code):** the first session after you install — once
**per machine** — the plugin does a one-time check of this rule
against your *existing* memories / `CLAUDE.md` / `AGENTS.md`, plus a one-time, read-only
**automation census** of what's already installed (Claude Code hooks, `crontab`, launch
agents, `~/.claude/scripts`, session crons).

What you'll see:
- **At session start**, a short banner — *👋 no-hidden-changes active — on your first message
  I'll check this rule against your existing setup, plus a quick inventory of installed
  automation…* It announces the check; it can't report a result yet (nothing has been read
  at that point).
- **After your first message**, a one-line result: 🟢 *zero conflicts, nothing to reconcile*
  and Claude continues with your request — or 🟡 *found something*, followed by a concise,
  per-item, **verbatim, default-keep** surface and a single informed offer. The census adds
  its findings to the same batch, in both directions: an installed automation with no record
  (offer to document it) and a record whose automation no longer exists (offer to correct it).
  Nothing is rewritten without your confirmation; files other tools read (e.g. `AGENTS.md`)
  are offered as diffs.

Why *per machine*: the reconciliation marker lives in `~/.claude`, which many people sync
across machines — so it's keyed by a stable machine identity, ensuring the census actually
runs on each machine whose crontab/launch agents are its own. After the first pass the
census does **not** re-run on its own. (v1.x re-armed it whenever the "set of installed
automation changed", via a fingerprint that hashed `~/.claude/scripts` — a workspace
sessions write helper scripts into near-daily — which re-armed the banner almost every
day; removed in 2.0.0.) Ongoing coverage is the *document-at-install* habit the rule asks
for; ask for a fresh census explicitly whenever you want one.

**Deferred reconciliation (v1.7.1+):** if you're not ready to run the pass, dismiss the offer and
it enters a "snoozed" state — a quiet banner ("reconciliation deferred since <date>") replaces the full
prompt, so the deferral is **visible, never hidden**. The pass re-arms only when the rule epoch
advances, never silently.

**What it cannot see:** the reconciliation reads your Claude Code memories / `CLAUDE.md` /
`AGENTS.md`, but it **cannot** read your claude.ai / Claude Desktop **Custom Instructions** —
those live server-side, out of a session's reach. If you keep this rule (or one that conflicts
with it) there, review that leg manually in Desktop.

Note that plugin hooks activate on the **next** session, so **start a fresh session after
installing** for the pass to run.

## Install — Claude Desktop / claude.ai (copy-paste)

These apps have no plugin marketplace. Open
[`templates/custom-instructions.md`](templates/custom-instructions.md) and paste
the rule block into **Settings → Custom Instructions** (or a Project's
instructions).

## Requirements and floor

Base floor = an untouched Mac: `/bin/sh`, `/bin/bash` 3.2, **no** Command Line Tools, no
Homebrew. This plugin is pure shell (no Python): the single door is the SessionStart hook
`hooks/reconcile-check.sh`, which already runs there.

| door | base-floor verdict | root-free route |
|---|---|---|
| SessionStart hook (`hooks/reconcile-check.sh` via `bash`) | WORKS | none needed — pure sh, bash 3.2 safe |

One base-floor gap was fixed: `cksum` is not part of base macOS, and the machine-key hash
silently produced an EMPTY key there (`global-reconciled-` markers). The hook now falls back
to `perl`'s core `Digest::MD5` (perl ships with macOS) and keeps `cksum` when present, so
marker keys stay compatible on CLT machines; if neither hasher exists it prints one reason
instead of writing an empty key.

`tests/test_doors.sh` asserts WORKS plus a non-empty host key at the base floor
(`floor-sandbox.sh macos`). Floor declared in `rtc-ship.json`: `shell_floor` 3.2 (door tests
as the floor test command).

## How it works

Skills are model-invoked: Claude consults one when the task matches its
description. The description here is tuned to fire the moment a change would hide
state, and to stay quiet on benign edits (typos, tests, renames, honest
deletions). The session nudge is a lightweight pointer that raises the odds the
skill fires when it matters — the same pattern the Superpowers framework uses.

It is **guidance, not a hard gate**: it prompts Claude to prefer the visible path
or flag the trade-off, not to block anything.

### `scripts/sudo-in-terminal.sh`

One piece of this plugin is not guidance but a tool, because one case cannot be solved by preferring
the visible path — it has to be *made* visible. `sudo` needs a TTY and an agent's shell tool has
none, so the password prompt never appears. The two tempting fixes are exactly the anti-patterns this
plugin exists to stop: a hidden sudo-free workaround, or claiming success because the command was
attempted. The script opens a real Terminal window with the command already running, then polls a
`--verify` condition and reports `VERIFIED` / `NOT_VERIFIED` — outcome, not assumption. With
`--verify`, an already-correct state prints `ALREADY_SATISFIED` and opens no window.

## License

MIT © Heiko Brantsch
