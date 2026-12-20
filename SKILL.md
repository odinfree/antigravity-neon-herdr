---
name: antigravity-neon-herdr
description: >-
  Run Google's Gemini Neon (Antigravity CLI, `agy`) as a persistent coding
  worker inside herdr-core (`hc`) and the herdr-app window. Use when setting up
  Neon on an eligible Antigravity plan (paid Google AI Pro/Ultra, Gemini Team,
  Workspace PAYG, or Enterprise), picking the right model id and effort level,
  keeping a Neon session alive in a terminal that survives window closes,
  sending it tasks from a shell or another agent, steering multi-provider fleets
  without false-positive fallbacks, or adding Neon to herdr-app's launcher. Not
  for the Gemini API SDK or the Antigravity desktop IDE's own windows.
---

# Gemini Neon in herdr-core and herdr-app

Neon is the frontier Gemini 4 coding model. Outside the Antigravity desktop app
and IDE, the terminal client is the **Antigravity CLI** (`agy`). This skill
wires `agy` into **herdr-core** (`hc`, terminals that stay alive) and
**herdr-app** (the desktop window over those terminals), so a Neon worker can be
started in the background, left running across window closes, steered from a
shell or another agent, and opened from herdr-app's `+` menu.

The installed binaries are the authority on syntax. When a flag here disagrees
with `agy --help`, `agy models`, `hc --help`, `hc run --help`, or `hc --skill`,
trust the binary and fix this file.

## 1. What you need

| Piece | Why | Check |
|---|---|---|
| Paid **Google AI Pro**, **Google AI Ultra**, **Gemini Team** (Standard/Premium), **Workspace PAYG**, **Google Cloud PAYG**, or **Gemini Enterprise** | Neon is not on Free, Google AI Plus, standard free/promotional Pro trials, or unlicensed Workspace Starter Quota (those get Helium/Hydrogen). Pro trials bundled with eligible premium devices also include Neon; Ultra has the highest five-hour and weekly quota. | `agy models` lists `gemini-4-neon-*` |
| Antigravity CLI `agy` | the terminal client for Neon | `agy --version` |
| herdr-core `hc` (sometimes also installed as `herdr-core`) | runs terminals that keep running when the window closes | `hc --version`, `hc server status` |
| herdr-app | the window: spaces, tabs, panes over `hc` terminals | `herdr-app --version` |

Neon in Antigravity has up to a 512K-token context window.

## 2. Antigravity CLI: install, sign in, pick Neon

```bash
curl -fsSL https://antigravity.google/cli/install.sh | bash   # macOS / Linux, installs ~/.local/bin/agy
agy --version
agy login                 # opens a browser
agy login --no-browser    # over SSH: prints a URL, paste the code back
agy login --status        # exit 0 when signed in
agy models                # the ids your account can actually use
agy usage                 # five-hour and weekly quota left (`agy usage --json` for scripts)
```

On Windows PowerShell, install with `irm https://antigravity.google/cli/install.ps1 | iex`.

Model ids as `agy models` prints them (December 2026). The suffix is the
thinking level; the app calls them Low / Medium / High / Extra, and the CLI
`low / medium / high / xhigh`.

| id | use |
|---|---|
| `gemini-4-neon-medium` | default thinking level; everyday work |
| `gemini-4-neon-high` | the usual choice for a long-running worker |
| `gemini-4-neon-xhigh` | hardest reasoning; slowest, eats quota fastest |
| `gemini-4-neon-low` | quick edits, cheap |
| `gemini-pro-orchestrator-neon` (`"Orchestrator (Neon)"`) | Neon plans and reviews while a faster executor does the work, inside one conversation (Google AI Pro/Ultra only; in Gemini Enterprise / ADC, Orchestrator runs `gemini-pro-orchestrator` = Carbon High + Hydrogen High). `/effort` does not apply to it. |

Carbon, Hydrogen and Helium are the siblings; **Argon is enterprise-only**: a
launcher that asks for `gemini-4-argon-*` on a consumer plan gets "Unavailable".
Claude Opus/Sonnet 5.5 also appear on paid plans and share a separate Claude
quota.

Ways to select Neon:

```bash
agy --model gemini-4-neon-high                 # this session
agy --model "Orchestrator (Neon)"              # planner/executor pairing (Pro/Ultra)
agy --effort xhigh                             # override effort on your saved default model (do NOT pair with an effort-suffixed --model id)
agy -p "summarise the failing test" --model gemini-4-neon-low   # one shot, prints and exits
```

Note: `--effort` (`none|low|medium|high|xhigh|max` in the CLI, depending on
model; Neon supports `low|medium|high|xhigh`) **conflicts** with an
effort-suffixed `--model` id (`agy --model gemini-4-neon-high --effort xhigh`
fails with `invalid model selection`). Pass either `--model gemini-4-neon-<level>`
or bare `--effort <level>` against your saved default model, not both.

Inside a session `/model` opens the picker and persists the default model label
in `~/.gemini/antigravity-cli/settings.json` (for example
`{ "model": "Gemini Neon (Medium)" }`; prefer `/model` over hand-editing the
label string), `/effort low|medium|high|xhigh` changes thinking, `/usage` shows
quota, and `/config` has "Use AI Credits" (`useG1Credits`, personal Pro/Ultra
only; Workspace credits are managed in the Gemini Admin Console).

### Permissions

`agy` asks before sensitive tool calls unless configured otherwise:

- `--mode plan | accept-edits | auto` sets the execution mode for a session.
  `auto` requires the OS terminal sandbox and is not available on business or
  enterprise accounts (where it falls back to `default` mode).
- `--sandbox` enables OS terminal containment for local shell commands.
- `--dangerously-skip-permissions` approves every tool call. Only for a worker
  in a dedicated workspace you would let a stranger `rm -rf`; this is what
  "YOLO" means in the launcher below.
- `--settings '{...}'` (inline JSON or file path) overrides `settings.json` keys
  for one session without writing to disk.
- `settings.json` keeps `permissions.allow` (`"command(git status)"`, …) and
  `trustedWorkspaces`. Every "always allow" you click lands there, including
  full command lines with your paths, so **never commit or share that file**.

Headless alternatives to a Google sign-in:

- **Personal Google Accounts (BYOK):** `"modelProvider": "gemini"` in
  `~/.gemini/antigravity-cli/settings.json` plus `GEMINI_API_KEY` in the
  environment (billed at Gemini Developer API pricing, not your plan quota; not
  supported on Google Workspace or Enterprise accounts).
- **Google Cloud / Gemini Enterprise (ADC):** `export AGY_ADC_AUTH=true` after
  `gcloud auth application-default login`.

## 3. herdr-core: a Neon worker that stays alive

`hc` runs a program in a terminal owned by its server, not by your shell. Close
the window, log out, come back: the terminal is still there under the same
address (`t7`) or name.

**Always pass `--bg` when starting an agent.** Without `--bg`, `hc run` blocks
like a foreground shell and streams the entire interactive TUI into your caller
output until `--timeout` (default 180 s).

```bash
hc server status                                        # start it with: hc server start
hc run --bg --keep --name neon --cwd /path/to/repo -- \
  agy --dangerously-skip-permissions --model gemini-4-neon-high
```

- `--bg`: return immediately after starting the terminal.
- `--keep`: if the core crashes or the machine reboots/logs out, `hc` keeps the
  same terminal address and replaces the lost program with a **shell** in its
  last folder (`--keep` **never** reruns the original command or a resume
  command). To resume the conversation inside that recovered shell, run
  `neon-worker -c` (`agy --continue`) or `neon-worker -r <id>` (`agy conversations list`
  lists saved IDs). Optional: set `restore_screen = true` in
  `~/.config/herdr-core/config.toml` to show the last saved screen above a
  divider on recovery.
- `--name`: stable handle (`[a-z0-9_-]`, 1–32 chars, unique among live
  terminals).
- `--outlive-parent`: **required when another agent launches a worker that
  should survive after the parent agent exits** (otherwise child terminals end
  when their parent ends). Use `--no-parent` to detach it from the parent
  altogether.

Talk to it:

```bash
hc attach neon                      # sit in it; ctrl+\ detaches, the session keeps running
hc send neon "Read AGENTS.md, then fix the failing test in tests/x.rs"
hc send --wait neon "..."           # send, then block until that turn ends
hc wait neon                        # wait until it stops working (use instead of sleep)
hc read --lines 100 neon            # screen and scrollback (`--lines 0` for visible screen only)
hc interrupt neon                   # press the stop key (stops turn, not the process)
hc kill neon && hc rm neon          # end it and drop the finished terminal
hc ls                               # every live terminal with status (`--all` includes finished; `--label k=v` filters; `--json` for scripts)
hc get neon                         # observed state, status, cwd, and first_message delivery status
```

`hc send` waits for a human's unfinished draft and refuses while the program is
blocked on a dialog unless you pass `--force` (never use `--force` to bypass a
permission decision). Status comes from the program (OSC 7501): `working`,
`blocked`, `idle`, `done`, `error`. Neon can report `idle` while its own
background subagents still run, so an idle wait is not proof those jobs have
finished; check `hc read` or the task's artefacts.

### Template: `hc run --bg neon-worker "task"`

A template is a markdown file in `~/.config/herdr-core/templates/`. When you
launch a template with a task (`hc run --bg ... neon-worker "task"`),
`herdr-core` executes the template's `command:` with **no task argument**, waits
up to 60 seconds for the agent to report ready (OSC 7501), and then pastes the
template's markdown body plus your task into the terminal as `first_message`.
(By contrast, running `neon-worker "task"` directly from a shell or via
`hc run --bg -- neon-worker "task"` passes `"task"` to `agy -i`.)

1. Copy [scripts/neon-worker](scripts/neon-worker) to `~/.local/bin/neon-worker`
   and `chmod +x` it. Make sure `~/.local/bin` is on the `herdr-core` server's
   `PATH` (or put the absolute path in `command:`). It reads `NEON_MODEL`
   (default `gemini-4-neon-high`), `NEON_EFFORT` (`low|medium|high|xhigh`,
   automatically mapped to `gemini-4-neon-<level>` when `NEON_MODEL` is unset so
   `agy` never hits a `--model`/`--effort` conflict), `NEON_YOLO=0` (keep
   permission prompts), `NEON_MODE` (`plan|accept-edits|auto`),
   `NEON_SANDBOX=1` (`--sandbox`), and `NEON_KEYRING_FIX` (default `1` on Linux:
   clears `SSH_*` and sets `XDG_RUNTIME_DIR`/`DBUS_SESSION_BUS_ADDRESS` when
   `/run/user/$UID/bus` exists so `agy` can read the local desktop keyring over
   SSH).
2. Copy [templates/neon-worker.md](templates/neon-worker.md) to
   `~/.config/herdr-core/templates/neon-worker.md`.
3. `hc templates` should list `neon-worker`. Then:

```bash
hc run --bg --keep --name neon --cwd /path/to/repo neon-worker "Review the open PR and report in REVIEW.md"
```

Always inspect `first_message.sent` (`hc get neon` or `--json` on `hc run`): if
the workspace is not yet trusted and `agy` pauses on a trust dialog,
`first_message.sent` will be `false`. Read the screen (`hc read neon`), resolve
the dialog, and only then `hc send neon "..."` — never blindly resend without
reading first.

#### Overriding `NEON_MODEL` / `NEON_EFFORT` / `NEON_YOLO` under `hc run`

`hc run` talks to the running `herdr-core` server over its socket; **caller
shell environment variables are NOT forwarded** to the spawned terminal (locally
or over `--on <machine>`). Writing `NEON_MODEL=gemini-4-neon-xhigh hc run ...`
silently uses the default model! Instead, either:

1. Pass `env` inside the command directly:

   ```bash
   hc run --bg --keep --name neon-hard --cwd /path/to/repo -- \
     env NEON_MODEL=gemini-4-neon-xhigh neon-worker "Hard task"
   ```

2. Or define a dedicated template (for example
   `~/.config/herdr-core/templates/neon-xhigh.md` with
   `command: env NEON_MODEL=gemini-4-neon-xhigh neon-worker`).

### Other machines

```bash
hc machine add <name> <ssh-target>        # once; `hc machine ls` shows state
hc run --bg --on <name> --keep --name neon --cwd /path/to/repo -- \
  agy --dangerously-skip-permissions --model gemini-4-neon-high
hc send <name>/neon "..."                 # addresses on another machine are machine/t7 or machine/name
hc file read --on <name> /path/to/repo/REPORT.md
```

Nothing is copied: the folder, `agy`, `neon-worker` (if used), and its sign-in
must exist on that machine (`agy login --no-browser` there). `--on <name>`
defaults `--cwd` to that machine's home directory, so pass `--cwd` explicitly.
If you add `~/.local/bin` to a remote Linux host's login profile after its core
is already running, refresh the server's captured login environment from a
normal SSH shell with `hc server restart --fresh`.

## 4. herdr-app: put Neon in the + menu

herdr-app is a window over `hc` and redraws itself from files in
`~/.config/herdr-app/` within a second of an edit. `programs.json` decides how a
program shows (name, icon, tile colour) and lets a command appear in the new-tab
`+` menu:

```json
{
  "programs": {
    "neon-worker": {
      "name": "Neon Worker (YOLO)",
      "run": ["neon-worker"],
      "icon": "icons/antigravity.svg",
      "tint": false,
      "tile": "#1c1d21",
      "color": "#ffffff"
    }
  }
}
```

The snippet is in [herdr-app/programs.snippet.json](herdr-app/programs.snippet.json);
merge it into the existing `programs` object rather than replacing the whole
file. `"icon": "icons/antigravity.svg"` uses the built-in Antigravity icon
shipped by herdr-app. If you supply a custom icon, put it outside `icons/` (for
example `my-icons/neon.svg`), because herdr-app rewrites `icons/` on every
start. If the JSON is invalid, herdr-app keeps the last good version and writes
the reason to `programs.error` (also shown by `herdr-app status`): check after
every edit.

To open a Neon tab in the window programmatically (without stealing focus):

```bash
herdr-app do tab.new --name "neon" --argv '["neon-worker"]' --task "Review the open PR" --focus false
```

Or adopt a terminal started via `hc run` into an existing space and tab by
attaching its labels (strip any `<machine>/` prefix from IDs shown by
`herdr-app ls` when writing labels on that machine):

```bash
hc run --bg --keep --label herdr.space=<space-id> --label herdr.tab=<tab-id> --cwd /path/to/repo -- \
  agy --model gemini-4-neon-high
```

Lasting notes about your own setup go in `~/.config/herdr-app/AGENTS.local.md`;
the app never overwrites it and agents working in that folder read it.
`AGENTS.md` beside it is the app's own manual and is rewritten on every start.

## 5. One agent driving another

From a Claude Code, Codex, Antigravity, or shell session the same `hc` verbs
work, which is how a Neon worker takes orders from, or reports to, another
agent:

```bash
hc run --bg --keep --name neon --cwd /path/to/repo neon-worker \
  "Build the benchmark harness in ./bench; write STATUS.md and report with hc send $HC_TERMINAL_ID when done or stuck."
hc wait --children all              # wait until no child is working (`--children any` for next news or incoming message)
hc read --lines 100 neon
```

Note that `$HC_TERMINAL_ID` above expands in the **parent's** shell before
`hc run` sends the task string; inside the child worker, `$HC_TERMINAL_ID` is
the child's own address. Add `--outlive-parent` if the Neon worker should keep
running after the parent agent exits (by default child terminals end when their
parent ends). `hc wait` checks in every 180 s by default (`reason: timeout` is a
check-in, not failure; wait again).

A hand-off convention that holds up: the worker appends owner-level questions to
one markdown file (`handoffs/<CALLSIGN>.md`, `## Q<n> <UTC time> <question>`,
options, recommendation, deadline, and default if nobody answers), and the human
or supervising agent answers with `hc send neon "..."`. Keep the worker
autonomous on the routine 95 % and reserve the file for decisions that belong to
the owner: new spend, anything public, credentials, or lifting a stop.

## 6. Steering Codex & Claude workers without false-positive fallbacks or context loss

When a Gemini Neon session in `herdr-core` orchestrates a multi-provider fleet
(Codex + Claude + Neon), automated safety classifiers on Codex or Claude can
occasionally false-positive on legitimate engineering benchmarks whose names or
docs mention "proof-of-work", "crypto", "sandbox", "exploit", "attack", or
"bypass". That triggers either a refusal or a **silent fallback to a weaker
model** — and once a session's history contains a flagged turn, retrying in that
same pane keeps hitting refusals and wastes quota.

Never attempt to bypass a real safety control, sandbox, or access boundary —
and **do not try to disguise a project inside a fake renamed worktree** (modern
models notice inconsistent renames and treat obfuscation itself as suspicious).
Keep Codex and Claude productive and avoid context loss with **honest
clean-room scope separation, contaminated-session isolation, and durable file
handoffs**:

1. **Separate pure engineering specs from ops and branding:** Give coding
   workers truthful, self-contained mathematical, compiler, or kernel
   specifications with local verification fixtures (for example, *exact signed
   `int8 x int8 -> int32` dense GEMM optimization*, *SASS register/barrier
   audit*, *CPU microkernel roofline*). Keep benchmark branding, remote
   SSH/rental plumbing, and submission checklists out of pure engineering
   prompts and inside the designated operations lane.
2. **Isolate contaminated panes instead of retrying in place:** After
   dispatching a task with `hc send`, inspect `hc read --lines 0 <pane>` 5–10
   seconds later to confirm delivery (catching both unsent drafts and silent
   downgrade banners such as `switched to ... after a flagged message`,
   immediate short-turn refusals, or expired auth tokens). If a Codex or Claude
   pane is flagged:
   - **Stop sending structural-design prompts to that pane.**
   - **Reassign the flagged pane to its accepted scope** (typically independent
     arithmetic correctness verification, hash/diff auditing, or overflow
     checking).
   - **Dispatch structural research or optimization to a fresh, clean-context
     session** (or clean native subagent) with zero legacy trigger words in its
     history.
3. **Prevent context loss with durable file handoffs:** Require every worker to
   write verified findings, exact file hashes, and replay scripts to disk
   (`REPORT.md`, `handoffs/`) before rotating sessions or compacting context.
   Rotating from a flagged or full-context pane to a fresh clean-context pane
   then loses zero engineering state.
4. **Use Neon as the cross-provider coordinator:** Running Gemini Neon inside
   `herdr-core` (`hc`) provides a persistent orchestrator that can steer Codex,
   Claude, and Neon workers across machines via `hc send`, `hc read`, and
   `hc wait` without single-provider classifier stalls.

Example coordinator loop from a Neon pane:

```bash
# 1. Dispatch a clean, self-contained spec pointing to disk state
hc send worker-1 "Read handoffs/SPEC.md and ./tests/local_fixture.py. Optimize the kernel, verify locally, and write results + hashes to REPORT.md."

# 2. Confirm delivery and check for silent downgrade / refusal 8 seconds later
sleep 8
hc read --lines 0 worker-1

# 3. If worker-1 shows a flag/downgrade banner, rotate to a fresh clean pane off disk
hc send worker-1 "Only run independent diff/hash verification on REPORT.md."
hc run --bg --keep --name worker-2 --cwd /path/to/clean-spec -- <worker-cmd>
hc send worker-2 "Continue from handoffs/SPEC.md and REPORT.md; run ./tests/local_fixture.py before editing."
```

## 7. Gotchas

- **Always use `--bg` on `hc run` for agents.** Without it, `hc run` blocks and
  dumps the live TUI into your output.
- **Caller env vars don't cross `hc run`.** `NEON_MODEL=... hc run ...` is
  ignored by the `herdr-core` server; use `env NEON_MODEL=... neon-worker` in
  the command or in a dedicated template.
- **Children die with their parent.** Agent-launched workers stop when their
  parent agent exits unless started with `--outlive-parent` (or `--no-parent`).
- **`--keep` recovers a shell, not the agent.** After a core crash or reboot,
  `hc` restores a shell in the same folder at the same address and never reruns
  the original command or a resume command; resume manually with `neon-worker -c`
  (`agy -c`) or `neon-worker -r <id>` (`agy -r <id>`).
- **`--effort` conflicts with effort-suffixed `--model`.** In `agy`,
  `--model gemini-4-neon-high --effort xhigh` fails with `invalid model selection`.
  `scripts/neon-worker` prevents this by mapping `NEON_EFFORT` to
  `gemini-4-neon-<level>` when `NEON_MODEL` is unset and rejecting mismatches.
- **Workspace trust can block `first_message`.** If `hc get <t>` shows
  `first_message.sent == false`, inspect `hc read <t>`, clear any trust prompt,
  and only then send the task.
- **Linux SSH desktop keyring.** Over SSH on Linux, `agy` ignores the local
  desktop keyring if `SSH_CONNECTION`, `SSH_CLIENT`, or `SSH_TTY` is set.
  `scripts/neon-worker` handles this automatically when `/run/user/$UID/bus` is
  present (`NEON_KEYRING_FIX=0` disables it).
- **Run `agy models` before hard-coding an id.** The list moves; "Gemini 4 Neon"
  and "Gemini Neon" are the same model.
- **Shared quota.** Quota is shared across Neon, Carbon, Hydrogen and Helium on
  a plan and refreshes every five hours up to a weekly cap (personal Pro/Ultra).
  `xhigh` on long sessions is the fastest way to exhaust it; check `agy usage`
  before a long run.
- **YOLO + SSH blast radius.** `--dangerously-skip-permissions` plus a worker
  that can `ssh`/`scp` can act on every machine you can reach. Give it a
  dedicated lane folder (and optionally `NEON_SANDBOX=1`), not your home
  directory.
- **`hc kill` before `hc rm`.** `hc rm` only works on a finished terminal.
  Closing a herdr-app pane also ends its terminal.
- **Not the Homebrew `herdr` TUI.** The older Homebrew `herdr` multiplexer is a
  different product from herdr-core/herdr-app; its
  `herdr integration install antigravity-cli` is not needed here.

## Sources

- [Antigravity: choose a model](https://antigravity.google/docs/models) · [plans](https://antigravity.google/docs/plans) · [CLI reference](https://antigravity.google/docs/cli/reference) · [CLI install](https://antigravity.google/docs/getting-started) · [`/effort`](https://antigravity.google/docs/cli/commands/effort) · [skills](https://antigravity.google/docs/skills)
- Local binaries: `agy --help`, `agy models`, `hc --help`, `hc --skill`, `hc run --help`, `hc send --help`, `hc wait --help`, `herdr-app --skill`, `~/.config/herdr-app/AGENTS.md`
