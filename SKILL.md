---
name: antigravity-neon-herdr
description: Run Google's Gemini Neon (Antigravity CLI, `agy`) as a persistent coding worker inside herdr-core (`hc`) and the herdr-app window. Use when someone wants to set up Neon on a Google AI Pro/Ultra plan, pick the right model id and effort level, keep a Neon session alive in a terminal that survives window closes, send it tasks from a shell or another agent, and make it show up in herdr-app's launcher. Not for the Gemini API SDK or for the Antigravity desktop IDE's own windows.
---

# Gemini Neon in herdr-core and herdr-app

Neon is the frontier Gemini 4 coding model. Outside the Antigravity IDE the way to drive it from a terminal is the **Antigravity CLI** (`agy`). This skill wires `agy` into **herdr-core** (`hc`, terminals that stay alive) and **herdr-app** (the desktop window over those terminals), so a Neon worker can be started, left running, talked to from a shell or from another agent, and found again after a reboot of the window.

The installed binaries are the authority on syntax. When a flag here disagrees with `agy --help`, `agy models`, `hc --help` or `hc run --help`, trust the binary and fix this file.

## 1. What you need

| Piece | Why | Check |
|---|---|---|
| Google AI **Pro or Ultra** (or an enterprise account) | Neon is not on Free/Plus; those get Hydrogen/Helium. Ultra has the highest five-hour and weekly quota. | `agy models` lists `gemini-4-neon-*` |
| Antigravity CLI `agy` | the terminal client for Neon | `agy --version` |
| herdr-core `hc` | runs terminals that keep running when the window closes | `hc --version`, `hc server status` |
| herdr-app | the window: spaces, tabs, panes over `hc` terminals | `herdr-app --version` |

Neon in Antigravity has a 512K-token context window (the raw API offers more; the CLI does not).

## 2. Antigravity CLI: install, sign in, pick Neon

```bash
curl -fsSL https://antigravity.google/cli/install.sh | bash   # macOS / Linux, installs ~/.local/bin/agy
agy --version
agy login                 # opens a browser
agy login --no-browser    # over SSH: prints a URL, paste the code back
agy login --status        # exit 0 when signed in
agy models                # the ids your account can actually use
agy usage                 # five-hour and weekly quota left
```

Model ids as `agy models` prints them (December 2026). The suffix is the thinking level; the app calls them Low / Medium / High / Extra, the CLI `low / medium / high / xhigh`.

| id | use |
|---|---|
| `gemini-4-neon-medium` | default thinking level; everyday work |
| `gemini-4-neon-high` | the usual choice for a long-running worker |
| `gemini-4-neon-xhigh` | hardest reasoning; slowest, eats quota fastest |
| `gemini-4-neon-low` | quick edits, cheap |
| `gemini-pro-orchestrator-neon` (`"Orchestrator (Neon)"`) | Neon plans and reviews, Hydrogen executes, inside one conversation. `/effort` does not apply to it. |

Carbon, Hydrogen and Helium are the cheaper siblings; **Argon is enterprise-only**: a launcher that asks for `gemini-4-argon-*` on a consumer plan gets "Unavailable". Claude Opus/Sonnet 5.5 also appear in the list on paid plans and share a separate Claude quota.

Ways to select Neon:

```bash
agy --model gemini-4-neon-high                 # this session
agy --model "Orchestrator (Neon)"              # planner/executor pairing
agy --effort xhigh                             # effort for this session only
agy -p "summarise the failing test" --model gemini-4-neon-low   # one shot, prints and exits
```

Inside a session `/model` opens the picker, `/effort low|medium|high|xhigh` changes thinking, `/usage` shows quota, `/config` has "Use AI Credits" for paid overage. The saved default lives in `~/.gemini/antigravity-cli/settings.json`:

```json
{ "model": "Gemini 4 Neon (Medium)" }
```

### Permissions

`agy` asks before each tool call unless told otherwise:

- `--mode plan | accept-edits | auto` sets the execution mode for a session.
- `--dangerously-skip-permissions` approves every tool call. Only for a worker in a folder you would let a stranger `rm -rf`; this is what "YOLO" means in the launcher below.
- `settings.json` keeps `permissions.allow` (`"command(git status)"`, `"command(rg)"`, …) and `trustedWorkspaces`. Every "always allow" you click lands there, including full command lines with your paths, so **never commit or share that file**.

Headless alternatives to a Google sign-in: `"modelProvider": "gemini"` in settings plus `GEMINI_API_KEY` (billed to the API, not the plan), or `AGY_ADC_AUTH=true` after `gcloud auth application-default login`.

## 3. herdr-core: a Neon worker that stays alive

`hc` runs a program in a terminal owned by its server, not by your shell. Close the window, log out, come back: the terminal is still there under the same address (`t7`) or name.

```bash
hc server status                                        # start it with: hc server start
hc run --keep --name neon -- agy --dangerously-skip-permissions --model gemini-4-neon-high
```

`--keep` lets `hc` recover the terminal in place after a server loss (Antigravity reports a resume command, so the conversation comes back; otherwise you get a shell in the same folder). `--name` gives you a stable handle; names are `[a-z0-9_-]`, up to 32 chars, unique among live terminals.

Talk to it:

```bash
hc attach neon                      # sit in it; ctrl+\ detaches, the session keeps running
hc send neon "Read AGENTS.md, then fix the failing test in tests/x.rs"
hc send --wait neon "..."           # send, then block until that turn ends
hc wait neon                        # wait until it stops working (use instead of sleep)
hc read neon                        # its screen and scrollback, as text
hc interrupt neon                   # press the stop key
hc kill neon && hc rm neon          # end it and drop the terminal
hc ls --table                       # every live terminal with status (working / idle / blocked)
```

`hc send` waits for a human's unfinished draft and refuses while the program is blocked on a dialog unless you pass `--force`. Status comes from the program (OSC 7501): `working`, `blocked`, `idle`, `done`. Neon can report `idle` while its own background subagents still run, so an idle wait is not proof those jobs have finished; check `hc read` or the task's artefacts.

### Template: `hc run neon-worker "task"`

A template is a markdown file in `~/.config/herdr-core/templates/`. The launcher it names takes the task as its argument and hands it to `agy -i`, so the worker opens on that prompt and stays interactive.

1. Copy [scripts/neon-worker](scripts/neon-worker) to `~/.local/bin/neon-worker` and `chmod +x` it. It reads `NEON_MODEL` (default `gemini-4-neon-high`) and `NEON_YOLO=0` to keep permission prompts on.
2. Copy [templates/neon-worker.md](templates/neon-worker.md) to `~/.config/herdr-core/templates/neon-worker.md`.
3. `hc templates` should list it. Then:

```bash
hc run --keep --name neon neon-worker "Review the open PR and report in REVIEW.md"
NEON_MODEL=gemini-4-neon-xhigh hc run --keep --name neon-hard neon-worker "..."
```

### Other machines

```bash
hc machine add <name> <ssh-target>        # once; `hc machine ls` shows state
hc run --on <name> --keep --name neon -- agy --model gemini-4-neon-high
hc send <name>/neon "..."                   # addresses on another machine are machine/t7 or machine/name
hc file read --on <name> ~/project/REPORT.md
```

Nothing is copied: the folder, `agy` and its sign-in must exist on that machine (`agy login --no-browser` there).

## 4. herdr-app: put Neon in the + menu

herdr-app is a window over `hc` and redraws itself from files in `~/.config/herdr-app/` within a second of an edit. `programs.json` decides how a program shows (name, icon, tile colour) and lets a command appear in the new-tab menu:

```json
{
  "programs": {
    "neon-worker": {
      "name": "Neon Worker (YOLO)",
      "run": ["neon-worker"],
      "icon": "icons/fleet-workers/antigravity.svg",
      "tint": false,
      "tile": "#1c1d21",
      "color": "#ffffff"
    }
  }
}
```

The snippet is in [herdr-app/programs.snippet.json](herdr-app/programs.snippet.json); merge it into the existing `programs` object, don't replace the file. If the JSON is invalid the app keeps the last good version and writes the reason to `programs.error`: check that file after every edit. Put your own icon somewhere outside `icons/` (that folder is rewritten by the app).

A terminal you start yourself with `hc run` appears in the window when it carries the space and tab labels:

```bash
hc run --keep --label herdr.space=<space-id> --label herdr.tab=<tab-id> -- agy --model gemini-4-neon-high
```

Lasting notes about your own setup go in `~/.config/herdr-app/AGENTS.local.md`; the app never overwrites it and agents working in that folder read it. `AGENTS.md` beside it is the app's own manual and is rewritten on every start.

## 5. One agent driving another

From a Claude Code, Codex or shell session the same `hc` verbs work, which is how a Neon worker takes orders from, or reports to, another agent:

```bash
hc run --keep --name neon neon-worker "Build the benchmark harness in ./bench; write STATUS.md when done"
hc wait --children all              # from the parent: until no child is working
hc read neon | tail -60
```

A simple hand-off convention that has held up: the worker appends questions to one markdown file (`handoffs/<CALLSIGN>.md`, `## Q<n> <UTC time> <question>`, options, its recommendation, a deadline and the default if nobody answers), and the human or the supervising agent answers with `hc send neon "..."`. Keep the worker on its own judgement for the routine 95 % and reserve the file for the decisions that are really the owner's: new spend, anything public, credentials, lifting a stop.

## 6. Gotchas

- Run `agy models` before hard-coding an id. The list moves; "Gemini 4 Neon" and "Gemini Neon" are the same model.
- Quota is shared across Neon, Carbon, Hydrogen and Helium on a plan and refreshes every five hours up to a weekly cap. `xhigh` on long sessions is the fastest way to hit it. `agy usage` before a long run.
- `--dangerously-skip-permissions` plus a worker that can `ssh`/`scp` is a worker that can act on every machine you can reach. Give it a lane folder and a `trustedWorkspaces` entry, not your home directory.
- `hc kill` ends the program; `hc rm` only works on a finished terminal. Closing a herdr-app pane also ends its terminal.
- A lost terminal recovered by `--keep` reruns the resume command, never the original task argument. Re-send the task if the conversation did not come back.
- The Homebrew `herdr` TUI multiplexer is a different product from herdr-core/herdr-app. Its `herdr integration install antigravity-cli` only installs a session hook for that TUI and is not needed here.

## Sources

- [Antigravity: choose a model](https://antigravity.google/docs/models) · [plans](https://antigravity.google/docs/plans) · [CLI install](https://antigravity.google/docs/install?tab=cli) · [`/effort`](https://antigravity.google/docs/cli/commands/effort)
- [Introducing Gemini 4 Neon (Google blog)](https://blog.google/innovation-and-ai/models-and-research/gemini-models/introducing-gemini-4-neon/)
- [Ultra plan in third-party coding agents](https://blog.google/innovation-and-ai/technology/developers-tools/google-ai-ultra-eligible-coding-agents/)
- Local binaries: `agy --help`, `agy models`, `hc --help`, `hc run --help`, `hc send --help`, `hc wait --help`, `~/.config/herdr-app/AGENTS.md`
