# Editing a file safely — detail

Moved verbatim from `SKILL.md` § "Editing a file: make it recoverable first, and keep its mode" in 2.1.5. `SKILL.md` keeps the imperative rules; this file keeps the reasoning, worked examples and incidents.

Two silent ways an edit destroys something the user cannot see going.

**Back up before editing uncommitted work.** Before editing a file, run `git status --porcelain <path>`. Any output — untracked, or tracked-but-dirty — means make it recoverable FIRST, by EITHER route: take a timestamped copy, **or commit it** (staged by path, on the right branch) so the commit is a reset point. Then edit. Which route is your call; the only bad outcome is editing uncommitted work destructively with no way back. **Tracked is not recoverable:** `git diff` shows working tree vs commit, so it renders your hunks and the user's uncommitted changes as one indivisible diff, and their work alone cannot be extracted from it. Never clobber uncommitted changes you did not make — assume they are work in progress. If the repo already has a backup convention (a `backups/` dir, purpose-tagged filenames), match it rather than inventing a parallel one. The copy costs nothing; skipping it costs the user's unsaved work.

**Preserve file permissions when rewriting.** `jq/sed ... > tmp && mv tmp file` (and plain `> file` recreation) makes a NEW file at the default umask, often 644 — silently widening a `600` secrets file such as a config holding an API key. Prefer in-place edits (the Edit tool, `sed -i`) that keep the inode's mode. If you must redirect-and-move, capture the original mode first (`stat -f %Sp` on macOS; `ls -l` can show an `@` xattr marker) and restore it with an explicit `chmod`, then compare before and after for anything sensitive.
