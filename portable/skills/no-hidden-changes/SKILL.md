---
name: no-hidden-changes
description: 'Use before adopting any change that disables, hides, parks, removes, or relocates something, or uses a custom side-channel (a `_disabled`/`_backup` key or shadow file) instead of a tool''s built-in toggle, menu, or setting. Also applies when a change keeps hiding state that has since become valid (stale state lies too), or ships an in-place edit to a versioned/published artifact (plugin, package, shared config) without bumping its version, or edits a DERIVED copy instead of its source (an installed plugin cache, a symlinked live file, a build output, a generated config) where the next update silently reverts it, or lands unrelated work as one lump on the default branch, switches the branch of a checkout other tooling resolves through, stages with `git add -A`, or rewrites published history (a force-push or a moved tag), or installs durable automation (a hook, cron job, launch agent, or background script) without first surveying for an existing mechanism that already does the job or recording what it installed. On first use after install (once per machine), also reconcile this rule against the user''s existing memories / CLAUDE.md / AGENTS.md — and take a one-time inventory of installed automation — surfacing contradictions, duplicates, or undocumented automation before they operate unseen. The test: will a future user opening the tool''s own native UI see accurate state, or will it look empty or broken? Prefer the native, visible path; if hidden state is unavoidable, flag it loudly. Don''t trigger on benign edits — typos, tests, cosmetic refactors, renames, or honest deletions where nothing is hidden.'
---

# No Hidden Changes

## The core principle

Prefer solutions that stay **discoverable, honest, and reversible** and that preserve a tool's native, vanilla UX. A clever or cheaper workaround that a future user (or session) can't see is not cheaper — the hidden cost lands later, as confusion or a false impression that something is broken.

## Red-flag signatures

Stop and apply this skill the moment a solution involves any of these:

- Moving, renaming, or commenting-out state/config out of the key, table, file, or directory a tool's own UI, menu, dashboard, or listing reads from.
- A custom side-channel: a `_disabled` / `_backup` / `_old` bucket, a shadow file, or a flag the native UI never reads.
- Suppressing, blanking, or fake-emptying a native view so it shows less than the truth.
- Choosing a bespoke hack over a documented native mechanism (per-item enable/disable, standard settings, a menu, a feature flag).
- Continuing to hide or filter something after the reason for hiding it has expired, so the native view now understates what is actually available.
- Shipping an in-place change to a versioned/published artifact (plugin, package, shared config) without bumping its version.
- Adding a recurring hook, cron job, or launch agent without first checking whether an existing mechanism already does the job — a duplicate hides from every native view.
- Installing durable automation (a hook, cron, agent, watcher, or background script) without recording it anywhere discoverable.
- Editing a **derived** copy instead of its source: an installed plugin cache, a symlinked live file, a build output, a generated config.
- Landing unrelated work as one lump on the default branch, or switching the branch of a checkout that other tooling resolves through.
- Rewriting published history (a force-push, a moved tag) so what a consumer already fetched no longer matches what is there now.

## The one check

> Will a future user or session, opening the tool's OWN native UI, see accurate, non-broken, self-explanatory state?

If the honest answer is "no — it'll look empty, absent, or wrong," the solution is hiding state. Change course or flag it loudly.

## The rule is symmetric: stale state lies too

Hiding is not only an act of *removal* — it is also *failing to restore*. If a change hid or filtered something for a documented reason ("hide the models the gateway can't serve"), and reality later changes so that reason no longer holds, then continuing to hide it makes the native view lie in the other direction: it now understates what is actually available.

Restoring the item **in the spirit of the change's original, documented intent, and telling the user you did it**, is therefore not a hidden change — it is the honest correction. Reflecting real, current state outranks re-asking permission to apply logic the user already approved. Automatic restoration is safe when it is:

- **additive-only and idempotent** — it re-adds, never removes, and does nothing once the item is back;
- **faithful to the documented intent** of the original change; and
- **announced** — the user is told what changed and why.

## Publishing a change: bump the version

Bump the version (`plugin.json` or the equivalent manifest) on every published change: the same version string with different behaviour is a hidden change. Detail: `references/version-control-history.md`.

## Survey before you build, and document what you install

- **Before building — survey** the surfaces that already hold automation (hooks config, `crontab`, launch agents, `~/.claude/scripts`, scheduled tasks, your notes/memory) and extend what is there instead of adding a rival: a duplicate hides from every native view.
- **After building — document** it in the most discoverable place (a memory/index entry, a comment at the install site, a README line), naming the mechanism, its trigger and where it lives.

Detail: `references/automation-survey-and-records.md`.

## Edit the source, not the derived copy

An installed plugin cache (`~/.claude/plugins/cache/<owner>/<plugin>/<version>/`), a symlinked live script, a build output, a generated config — these are **derived artifacts**, and editing one is a hidden change in its purest form. The change works immediately, which is exactly what makes it dangerous:

The next update silently reverts it, and it never ships.

- **Find the writer and change that:** locate the source repo (`homepage`/`repository` in `plugin.json`, a local clone, or a fresh clone), ship it, refresh the installed copy. No source? Ask; never quietly edit the cache. A stopgap cache edit is unfinished until recorded durably (the file, the change, and that an update reverts it).
- **Confirm which copy your change must reach:** an installed copy older than the repo runs older code.
- **Test from the checkout:** `claude --plugin-dir <checkout>`. A relative-path local marketplace COPIES, and `plugin update` is version-gated (exit 0, nothing copied): bump the dev version each round; verify by an observable change in the installed path, never an exit code.
- **Generated file?** Patch the generator and its test, not the output.

Detail: `references/derived-copies.md`.

## Keep history honest: branch, stage by path, never rewrite

The same discoverability test applies to version control, where the "native UI" is the history itself.

- **Branch per topic**, commit in coherent units, say WHY. If one change could be rejected while the other still merges, they are separate branches.
- **A shared checkout's branch is global state** (symlinks, a plugin cache, a launcher): use `git worktree add`, never switch it.
- **Stage by path**, never `git add -A` / `git add .`; check `git diff --staged` before committing.
- **New private file?** Run `git check-ignore -v <path>` before its first commit: no output is the warning.
- **Never force-push or move a published tag unasked.** Merge, never rebase, into a pushed branch; fix forward as the next version; publish an asset before a documented URL points at it. A force-push does not remove a leaked secret.
- **EXCEPTION:** a tag whose own commit has disagreeing version surfaces is fixed and moved, saying so plainly.

Detail: `references/version-control-history.md`.

## Editing a file: make it recoverable first, and keep its mode

- **Back up before editing uncommitted work:** `git status --porcelain <path>` non-empty ⇒ take a timestamped copy or commit it first. Tracked is not recoverable; never clobber changes you did not make.
- **Preserve file permissions:** a redirect-and-`mv` rewrite recreates the file at the default umask (a `600` secrets file becomes 644). Prefer in-place edits, or capture and restore the mode.

Detail: `references/editing-files-safely.md`.

## Prefer native mechanisms

Reach first for what the tool ships with: per-item toggles, documented settings, standard menus, feature flags. These keep the change visible where users expect to find it, and reversible by someone who has never heard of your workaround. A native path that costs a little more is usually worth it.

### When the native path needs a human, hand it over — do not route around it

A command that needs a human (macOS `sudo` has no TTY in an agent's shell) is handed over, never routed around nor reported done because it was attempted: `scripts/sudo-in-terminal.sh --command "<cmd>" --verify '<test>' --label "<what>"` opens it in Terminal.app and reports `VERIFIED` / `NOT_VERIFIED`. Always pass `--verify`: an already-correct state prints `ALREADY_SATISFIED` and opens no window.

Detail and a worked example: `references/native-paths.md`.

## When hidden state is truly unavoidable

Sometimes there is no native mechanism. Then treat invisibility as a real cost, not a neutral: surface it loudly, document it in the most discoverable place available, and prefer a form that explains itself in place (a clearly-named marker, an in-UI note) over a silent side-channel. Optimize for the person who will find this later without knowing the trick exists.

## Reconcile with the user's existing guidance

On the first session after install on a machine (a SessionStart banner announces it), reconcile this rule with the user's memories / `CLAUDE.md` / `AGENTS.md` and take a one-time automation census. Triage silently first: nothing found ⇒ one 🟢 line, then the request; findings ⇒ one 🟡 line, then per item — quote contradictions **verbatim**, default to keeping the user's instruction, never blind-apply, never auto-commit `AGENTS.md`, record declines. Write the marker only after the pass completes; a dismissed pass writes the snooze marker.

Read `references/first-run-reconciliation.md` before running the pass (marker paths, snooze states, census rules).

## Canonical anti-pattern

Disabling MCP servers by moving them into a custom `mcpServers_disabled` key empties the native `/mcp` menu; keep them registered and use the native per-session disable. Detail: `references/native-paths.md`.

## When NOT to apply

This skill is not a tax on ordinary work. Stay quiet for typo fixes, adding tests, cosmetic refactors, renames-for-clarity, and genuine intentional deletions — anything where nothing is being hidden, relocated, or made to fake an empty or broken native view.

## Branding (👁️)

When you begin working under this skill, lead your first substantive reply with "👁️ no-hidden-changes:" so the user can see which plugin just became active.
