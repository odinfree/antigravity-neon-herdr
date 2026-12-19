#!/usr/bin/env bash
# Offline smoke test for antigravity-neon-herdr setup files.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"

echo "[1/5] bash syntax check: scripts/neon-worker"
bash -n "$ROOT/scripts/neon-worker"

echo "[2/5] --help output check (must not invoke agy)"
help_out="$("$ROOT/scripts/neon-worker" --help)"
grep -q "NEON_MODEL" <<<"$help_out"
grep -q "NEON_EFFORT" <<<"$help_out"
grep -q "NEON_KEYRING_FIX" <<<"$help_out"

echo "[3/5] JSON check: herdr-app/programs.snippet.json"
python3 - "$ROOT/herdr-app/programs.snippet.json" <<'PY'
import json, sys
data = json.load(open(sys.argv[1]))
entry = data["programs"]["neon-worker"]
assert entry["run"] == ["neon-worker"], entry
assert entry["name"] and entry["icon"], entry
PY

echo "[4/5] Frontmatter checks: SKILL.md and templates/neon-worker.md"
python3 - "$ROOT/SKILL.md" "$ROOT/templates/neon-worker.md" <<'PY'
import sys
for path, req in [
    (sys.argv[1], ("name:", "description:")),
    (sys.argv[2], ("name:", "description:", "command:")),
]:
    text = open(path).read()
    assert text.startswith("---\n"), f"{path}: missing frontmatter"
    fm = text.split("---\n", 2)[1]
    for key in req:
        assert key in fm, f"{path}: missing {key}"
PY

echo "[5/5] Mock agy invocation check (args + env forwarding)"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT
cat > "$tmpdir/agy" <<'MOCK'
#!/usr/bin/env bash
printf '%s\n' "$@"
MOCK
chmod +x "$tmpdir/agy"
out="$(PATH="$tmpdir:$PATH" NEON_MODEL=gemini-4-neon-xhigh NEON_EFFORT=high NEON_YOLO=0 NEON_MODE=plan NEON_SANDBOX=1 NEON_KEYRING_FIX=0 "$ROOT/scripts/neon-worker" "hello world")"
grep -qx -- "--model" <<<"$out"
grep -qx -- "gemini-4-neon-xhigh" <<<"$out"
grep -qx -- "--effort" <<<"$out"
grep -qx -- "high" <<<"$out"
grep -qx -- "--mode" <<<"$out"
grep -qx -- "plan" <<<"$out"
grep -qx -- "--sandbox" <<<"$out"
grep -qx -- "-i" <<<"$out"
grep -qx -- "hello world" <<<"$out"
if grep -qx -- "--dangerously-skip-permissions" <<<"$out"; then
  echo "FAIL: NEON_YOLO=0 still passed --dangerously-skip-permissions" >&2
  exit 1
fi

echo "ALL 5 CHECKS PASSED"
