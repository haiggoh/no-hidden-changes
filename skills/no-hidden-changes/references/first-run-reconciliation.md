# First-run reconciliation — the full procedure

Moved verbatim from `SKILL.md` § "Reconcile with the user's existing guidance" in 2.1.5. `SKILL.md` keeps the imperative rules; this file keeps the reasoning, worked examples and incidents.

Almost everyone installs this rule *on top of* an existing setup. Old standing
guidance can **contradict**, **duplicate**, or **overlap** it — and letting that
sit unsurfaced is itself a hidden change. So on the first session after install
on a machine (a SessionStart banner announces it), and reactively when
the rule is about to apply, reconcile it with the user's guidance — **triage
first, and be brief.**

**Triage first — before saying anything.** Silently read the readable guidance
and compare it to the rule:

- **Sources you can read (Claude Code):** global auto-memory (`~/.claude`
  `MEMORY.md` + memory dir) and `CLAUDE.md` / `AGENTS.md`. You **cannot** read
  claude.ai/Desktop custom instructions.
- **Nothing to reconcile** (the common case): write the marker(s) and reply with
  a single line led by 🟢 — *"🟢 Checked your existing setup — zero conflicts,
  nothing to reconcile."* — then go straight to the user's actual request. Do
  **not** explain the feature at length.
- **Something to reconcile:** lead with one 🟡 line — *"🟡 Found N item(s) worth
  reconciling — below."* — then surface it concisely (below). Only in this path,
  add a short note that Desktop custom instructions couldn't be read.

**Surfacing a finding — surface first, change only after an informed, per-item
choice; never silently, never a blind "apply all":**

- **Contradiction** — quote the conflicting instruction **verbatim** and explain
  the clash **neutrally**: both it and the rule as possibly-intentional (no "old
  one is wrong/regretted" framing). Recommend the transparency-improving change,
  but **default to keeping** the existing instruction unless the user actively
  chooses to change it.
- **Duplication** — point out the near-identical rule; propose one canonical
  source. If the near-duplicate is *this plugin's own shipped text* (pasted
  template / reinstall), keep the user's on-disk copy (it survives uninstall).
- **Overlap** — state how you'll reconcile and confirm, per item.

**One informed batch (opt-in):** show **all** proposed before/after diffs
together for a single approval — the user may take the set, a subset, or none.
Review-then-approve, not blind-apply.

**Persisting a resolution:**
- Personal auto-memory / *uncommitted* `CLAUDE.md` → edit in place after
  confirmation; treat the `MEMORY.md` index entry and its linked note as one unit.
- *Committed* `CLAUDE.md`, and **always** `AGENTS.md` (other tools read it) →
  propose a diff to commit; never auto-commit, and flag `AGENTS.md`'s cross-tool reach.
- **Record declines** as durable notes ("kept X over the rule on <date>") and
  respect them — never re-nag a settled decision.

**The once-only marker:** the SessionStart prompt gives you the marker path(s)
and the reconciliation version. Write the version into the marker **only after
the pass completes** — never before.

**Deferred (snooze) state (v1.7.1+; epoch-only since 2.0.0):** if the user is not ready to run the pass,
they may **dismiss** it. In that case, write a *snooze marker* instead of the
completed marker — `global-snoozed-<machine>` — recording
the epoch and the date. This creates a
third state distinct from both "unreconciled" and "reconciled":
- **Unreconciled:** full banner + prompt (re-offers every session)
- **Snoozed:** quiet banner "reconciliation deferred since <date>" (visible, not hidden)
- **Reconciled:** no banner, pass complete

A snooze is **valid** while the stamped epoch equals the current `RECON_RULES_VERSION`.
If the epoch advances, the snooze **expires and re-arms honestly** — never
silently. This satisfies the plugin's own rule: the deferred state is surfaced,
never hidden.

**The once-only marker path** (for a completed pass):
- Global: `~/.claude/.no-hidden-changes/global-reconciled-<machine>` — the only
  marker. Since 2.0.0 there is no per-project pass and no surfaces baseline;
  leftover `proj_*` / `surfaces-*` files from 1.x are inert and never read again.

**Automation census (first global pass per machine).** The same first-run pass also takes a one-time, read-only inventory of
installed automation — Claude Code hooks, `crontab`, launch agents,
`~/.claude/scripts`, and session crons — and cross-checks it against your
discoverable records. Surface it **two-directionally** in the same 🟢/🟡 batch: an
active automation with no record (offer to document it, naming mechanism, trigger,
and location) and a record whose automation no longer exists (offer to correct it),
both DEFAULT-KEEP and per-item, never written silently. Exclude this plugin's own
hook and OS/vendor-managed entries. This clears the *pre-existing* backlog once;
keeping it current afterward is the document-at-install duty above — **not** a
recurring scan, and (since 2.0.0) not a hook-side change detector either: the v1.x
surfaces fingerprint hashed `~/.claude/scripts` — a workspace sessions write into
near-daily — and re-armed the banner almost every day.
