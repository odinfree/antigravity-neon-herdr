# antigravity-neon-herdr

An agent skill for running Google's **Gemini Neon** (Antigravity CLI, `agy`) as a persistent coding worker inside **herdr-core** (`hc`) and the **herdr-app** window.

Read [SKILL.md](SKILL.md). It covers: eligible Antigravity plans, installing and signing in to `agy`, exact Neon model ids and `--effort` rules, permission modes, keeping a Neon session alive with `hc run --bg --keep` (and `--outlive-parent`), driving it with `hc send` / `hc wait` / `hc read`, a `neon-worker` launcher and `hc` template, the herdr-app `programs.json` entry, agent-to-agent hand-off, **multi-provider fleet steering (keeping Codex & Claude productive without false-positive fallbacks or context loss)**, and gotchas.

## Install as a skill

```bash
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.agents/skills/antigravity-neon-herdr   # Antigravity CLI / cross-agent
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.claude/skills/antigravity-neon-herdr   # Claude Code
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.codex/skills/antigravity-neon-herdr    # Codex
```

(For Antigravity-only global precedence over `~/.agents/skills/`, clone into `~/.gemini/config/skills/antigravity-neon-herdr`.)

## Install the worker pieces

```bash
install -m 755 scripts/neon-worker ~/.local/bin/neon-worker
mkdir -p ~/.config/herdr-core/templates && cp templates/neon-worker.md ~/.config/herdr-core/templates/
# merge herdr-app/programs.snippet.json into ~/.config/herdr-app/programs.json
hc run --bg --keep --name neon --cwd /path/to/repo neon-worker "your first task"
```

Requires an Antigravity plan that includes Neon (paid Google AI Pro, Google AI Ultra, Gemini Team, Workspace PAYG, Google Cloud PAYG, or Gemini Enterprise — not Free, Plus, or standard Pro trials), `agy`, `hc`, and `herdr-app`.

## Verify

```bash
bash tests/test_setup.sh
```

## Layout

```
SKILL.md                         the skill
scripts/neon-worker              launcher: NEON_MODEL, NEON_EFFORT, NEON_YOLO, NEON_MODE, NEON_SANDBOX, NEON_KEYRING_FIX
templates/neon-worker.md         herdr-core template -> hc run --bg --keep neon-worker "task"
herdr-app/programs.snippet.json  + menu entry for herdr-app (uses built-in icons/antigravity.svg)
tests/test_setup.sh              offline unit & static checks (+ isolated hc template test if hc is installed)
```

Apache-2.0.
