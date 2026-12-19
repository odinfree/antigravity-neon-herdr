# antigravity-neon-herdr

An agent skill for running Google's **Gemini Neon** (Antigravity CLI, `agy`) as a persistent coding worker inside **herdr-core** (`hc`) and the **herdr-app** window.

Read [SKILL.md](SKILL.md). It covers: which Google AI plan you need, installing and signing in to `agy`, the exact Neon model ids and effort levels, permission modes, keeping a Neon session alive with `hc run --bg --keep`, driving it with `hc send` / `hc wait` / `hc read`, a `neon-worker` launcher and `hc` template, the herdr-app `programs.json` entry, agent-to-agent hand-off, **multi-provider fleet steering (keeping Codex & Claude productive without false-positive fallbacks or context loss)**, and gotchas.

## Install as a skill

```bash
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.claude/skills/antigravity-neon-herdr   # Claude Code
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.codex/skills/antigravity-neon-herdr    # Codex
```

## Install the worker pieces

```bash
install -m 755 scripts/neon-worker ~/.local/bin/neon-worker
mkdir -p ~/.config/herdr-core/templates && cp templates/neon-worker.md ~/.config/herdr-core/templates/
# merge herdr-app/programs.snippet.json into ~/.config/herdr-app/programs.json
hc run --bg --keep --name neon neon-worker "your first task"
```

Requires a Google AI Pro or Ultra plan (Neon is not on Free/Plus), `agy`, `hc` and `herdr-app`.

## Layout

```
SKILL.md                         the skill
scripts/neon-worker              launcher: NEON_MODEL, NEON_EFFORT, NEON_YOLO, NEON_MODE, NEON_SANDBOX, NEON_KEYRING_FIX; task -> agy -i
templates/neon-worker.md         herdr-core template -> hc run --bg --keep neon-worker "task"
herdr-app/programs.snippet.json  + menu entry for herdr-app
tests/test_setup.sh              offline smoke test for script, JSON, and frontmatter
```

Apache-2.0.
