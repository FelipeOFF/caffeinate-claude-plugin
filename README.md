# caffeinate — keep your Mac awake while Claude Code works

A tiny [Claude Code](https://claude.com/claude-code) plugin for **macOS**. It keeps your
display awake while Claude is processing, and lets your Mac sleep normally again the
moment Claude stops.

No menu-bar app, no daemon, no config. It just wraps the `caffeinate` utility that
already ships with macOS, driven by Claude Code's own lifecycle hooks.

---

## Why

When you send Claude Code off on a long task and step away, macOS happily dims and
sleeps the display mid-run. This plugin holds the display awake **only while Claude is
actually working** — not the whole time the terminal is open — so you don't trade a
finished task for a Mac that never sleeps.

---

## How it works

The plugin registers three hooks (see [`.claude-plugin/plugin.json`](.claude-plugin/plugin.json)):

| Hook | When it fires | What it does |
| --- | --- | --- |
| `UserPromptSubmit` | You send a prompt | Starts `caffeinate -di` in the background |
| `Stop` | Claude finishes responding | Kills the `caffeinate` it started — unless background work is still running |
| `SessionEnd` | The session closes | Safety net — kills any leftover `caffeinate` |

The flags:

- **`-d`** — prevent the **display** from sleeping (this is the "screen stays on" part)
- **`-i`** — prevent **idle** system sleep

### Background work keeps it awake

`Stop` fires the moment the main agent yields its turn — which happens *while*
subagents, workflows, and background shells are still running. Releasing the display
there would put the Mac to sleep mid-task, which is exactly when you walked away.

So `Stop` reads the `background_tasks` list Claude Code sends in the hook payload:

```json
"background_tasks": [
  { "id": "w5a1ll2ir", "type": "workflow", "status": "running", "name": "ping" }
]
```

A non-empty list means work is still in flight, and the plugin leaves `caffeinate`
alone. The harness fires another `Stop` once that work finishes — that one sees an
empty list and releases the display. Covers all three task types (`subagent`,
`workflow`, `shell`) without caring which. `SessionEnd` carries no `background_tasks`
at all, so it always releases: the safety net if a final `Stop` never arrives.

### Per-session, not global

Naively you'd just run `pkill caffeinate` on stop — but that would also kill
`caffeinate` started by *other* Claude sessions or apps (Amphetamine, a manual
`caffeinate`, etc.).

Instead, each session records the PID it started in
`$TMPDIR/claude-caffeinate-<session_id>.pid` and only ever kills **that** PID. Multiple
Claude Code windows can run side by side without stepping on each other. Starting is
idempotent too: if a session is already caffeinated, a new prompt won't spawn a second
process.

### Safe on non-macOS

`caffeinate` is macOS-only. On any other OS the start script detects its absence and
exits cleanly, so the plugin is harmless if it ends up on Linux/WSL.

---

## Install

In Claude Code, add this repo as a plugin marketplace, then install the plugin:

```
/plugin marketplace add FelipeOFF/caffeinate-claude-plugin
/plugin install caffeinate@caffeinate
```

Restart Claude Code (or run `/hooks` once) so the new hooks load.

That's it. Next time you send a prompt, your Mac stays awake until Claude is done.

---

## Verify it's working

Send any prompt, and while Claude is working, in another terminal run:

```bash
pgrep -l caffeinate
```

You should see one (or more) `caffeinate` processes. Once Claude stops responding,
run it again — they're gone. Launch a workflow or a background subagent and the
processes stay up until that work finishes, not just until Claude's reply lands.

The scripts also ship a self-check:

```bash
bash scripts/test-caffeinate.sh
```

---

## Uninstall

```
/plugin uninstall caffeinate@caffeinate
```

If you ever want to be sure nothing is left running:

```bash
pkill caffeinate
rm -f "${TMPDIR:-/tmp}"/claude-caffeinate-*.pid
```

---

## Manual alternative (no plugin)

If you'd rather not install a plugin, you can wrap Claude Code itself:

```bash
caffeinate -di claude
```

That keeps the Mac awake for the *entire* lifetime of the process — blunter than the
hook-based approach, which only holds it while Claude is actively working.

---

## License

MIT © [Felipe Oliveira](https://github.com/FelipeOFF)
