# Native paths — the sudo handover in full, and the canonical anti-pattern

Moved verbatim from `SKILL.md` § "Prefer native mechanisms / Canonical anti-pattern" in 2.1.5. `SKILL.md` keeps the imperative rules; this file keeps the reasoning, worked examples and incidents.

The worst version of this rule's failure is a command that *cannot* prompt. On macOS, `sudo` needs a
TTY, and an agent's shell tool has none — so the prompt never appears, the command fails, and the
tempting fixes are both anti-patterns: build a sudo-free workaround (a hidden side-channel), or
report success because the command was *attempted* (a claim without evidence).

`scripts/sudo-in-terminal.sh` is the visible path instead. It drives Terminal.app via osascript so
the command is already entered and running, the human only types their password, and then it **polls
a `--verify` condition and reports `VERIFIED` / `NOT_VERIFIED`** — so success is confirmed by outcome
rather than assumed:

```sh
scripts/sudo-in-terminal.sh \
  --command "sudo xcode-select -s /Applications/Xcode.app/Contents/Developer" \
  --verify  '[ "$(xcode-select -p)" = "/Applications/Xcode.app/Contents/Developer" ]' \
  --label   "point xcode-select at full Xcode"
```

Always pass `--verify`. With it, an already-correct state prints `ALREADY_SATISFIED` and **opens no
window at all**, so the visible path never becomes a nag — which is the same reason this rule treats
stale hidden state as a lie: interrupting someone about a change that already happened is its own
kind of inaccuracy.

Disabling MCP servers by moving them out of the `mcpServers` config key into a custom `mcpServers_disabled` key. It works — but the native `/mcp` menu then shows up **empty**, which a returning user reads as deceptive or broken. The discoverable alternative: keep the servers registered/visible and use the native per-session disable, accepting the small, honest cost.
