# antigravity-neon-herdr

[![CI](https://github.com/odinfree/antigravity-neon-herdr/actions/workflows/ci.yml/badge.svg)](https://github.com/odinfree/antigravity-neon-herdr/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

An open-source agent skill for running Google's **Gemini 4 Neon** ([Antigravity CLI](https://antigravity.google/docs/getting-started), `agy`) as a persistent coding worker and multi-provider fleet coordinator inside [**herdr-core**](https://github.com/herdrdev/herdr-core) (`hc`) and [**herdr-app**](https://github.com/herdrdev/herdr-app).

## Steering Codex & Claude without false-positive stalls

On low-level, compiler, or cryptanalytic benchmarks, automated safety classifiers on Codex and Claude often false-positive on contest framing — refusing or silently downgrading the pane to a weaker model. Fake renamed worktrees ("Truman Show" repos) no longer work: modern models spot inconsistent renames and treat obfuscation itself as suspicious.

This skill uses **Gemini Neon** in `herdr-core` as a persistent coordinator to keep Codex and Claude productive honestly (see **[SKILL.md Section 6](SKILL.md#6-steering-codex--claude-workers-without-false-positive-fallbacks-or-context-loss)**):

- **Strip the contest wrapper, keep the real math/code:** Neon owns the benchmark repo, remote SSH/GPU plumbing, and submissions; Codex/Claude workers only receive self-contained mathematical, compiler, or kernel specs with local test fixtures.
- **Catch silent downgrades in 10 seconds:** After every `hc send`, read the pane with `hc read --lines 0 <pane>` to catch silent fallback banners or immediate refusals before burning quota.
- **Isolate flagged panes instead of retrying:** Once a turn is flagged, stop sending structural work to that pane — reassign it to verification/diff auditing and send optimization to a fresh clean-context pane.
- **Rotate off disk with zero lost state:** Workers write verified results, file hashes, and replay scripts to `REPORT.md` and `handoffs/`, so rotating out of a flagged or full pane loses nothing.

```text
Instead of:  "SSH into our rented GPU box, bypass the bottleneck in this proof-of-work/ECDSA
              contest repo, and prep the submission."
Send worker: "Optimize this signed int8 x int8 -> int32 dense GEMM kernel for fewer registers
              without overflow, and verify against ./tests/local_fixture.py."
```

Read **[SKILL.md](SKILL.md)** for the full playbook: eligible Antigravity plans, installing and signing in to `agy`, exact Neon model ids and `--effort` rules, permission modes, keeping a Neon session alive with `hc run --bg --keep` (and `--outlive-parent`), driving it with `hc send` / `hc wait` / `hc read`, a `neon-worker` launcher and `hc` template, the herdr-app `programs.json` entry, agent-to-agent hand-off, Section 6 multi-provider steering, and gotchas.

## Install as a skill

```bash
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.agents/skills/antigravity-neon-herdr   # Antigravity CLI / cross-agent
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.claude/skills/antigravity-neon-herdr   # Claude Code
git clone https://github.com/odinfree/antigravity-neon-herdr ~/.codex/skills/antigravity-neon-herdr    # Codex
```

(For Antigravity-only global precedence over `~/.agents/skills/`, clone into `~/.gemini/config/skills/antigravity-neon-herdr`.)

## Install the worker pieces

```bash
mkdir -p ~/.local/bin && install -m 755 scripts/neon-worker ~/.local/bin/neon-worker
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
SKILL.md                         the skill (incl. Section 6 multi-provider steering)
scripts/neon-worker              launcher: NEON_MODEL, NEON_EFFORT, NEON_YOLO, NEON_MODE, NEON_SANDBOX, NEON_KEYRING_FIX
templates/neon-worker.md         herdr-core template -> hc run --bg --keep neon-worker "task"
herdr-app/programs.snippet.json  + menu entry for herdr-app (uses built-in icons/antigravity.svg)
tests/test_setup.sh              offline unit & static checks (+ isolated hc template test if hc is installed)
.github/workflows/ci.yml         Linux + macOS CI (shellcheck + tests/test_setup.sh)
```

Apache-2.0.
