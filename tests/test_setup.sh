#!/usr/bin/env bash
# Offline verification suite for antigravity-neon-herdr setup files.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LAUNCHER="$REPO_ROOT/scripts/neon-worker"
TEMPLATE="$REPO_ROOT/templates/neon-worker.md"
SNIPPET="$REPO_ROOT/herdr-app/programs.snippet.json"
SKILL="$REPO_ROOT/SKILL.md"
README="$REPO_ROOT/README.md"

PASS=0
FAIL=0

assert_eq() {
  local name="$1" expected="$2" actual="$3"
  if [[ "$expected" == "$actual" ]]; then
    printf 'PASS  %s\n' "$name"
    PASS=$((PASS + 1))
  else
    printf 'FAIL  %s\n  expected: %s\n  actual:   %s\n' "$name" "$expected" "$actual" >&2
    FAIL=$((FAIL + 1))
  fi
}

assert_rc() {
  local name="$1" expected_rc="$2"
  shift 2
  set +e
  "$@" >/dev/null 2>&1
  local rc=$?
  set -e
  assert_eq "$name" "$expected_rc" "$rc"
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# 1. Syntax & executable bit
bash -n "$LAUNCHER"
assert_eq "launcher syntax valid" "0" "$?"
[[ -x "$LAUNCHER" ]]
assert_eq "launcher is executable" "0" "$?"

# 2. Stub agy binary that prints its argv joined by '|'
mkdir -p "$TMP/bin"
cat > "$TMP/bin/agy" <<'EOF'
#!/usr/bin/env bash
if [[ "${1:-}" == "--version" ]]; then
  echo "1.6.1-stub"
  exit 0
fi
printf '%s\n' "$@" | paste -sd '|' -
EOF
chmod +x "$TMP/bin/agy"

FAKE_HOME="$TMP/home"
mkdir -p "$FAKE_HOME"

# --help / -h must exit 0 without requiring agy
out="$(env -i HOME="$FAKE_HOME" PATH="/usr/bin:/bin" "$LAUNCHER" --help)"
grep -Fq "NEON_MODEL" <<<"$out" && grep -Fq "NEON_EFFORT" <<<"$out" && grep -Fq "NEON_KEYRING_FIX" <<<"$out"
assert_eq "--help prints usage without requiring agy" "0" "$?"

# Missing agy must exit 127
assert_rc "missing agy exits 127" 127 env -i HOME="$FAKE_HOME" PATH="/usr/bin:/bin" "$LAUNCHER"

# --version
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" "$LAUNCHER" --version)"
assert_eq "--version proxies to agy --version" "1.6.1-stub" "$out"

# Default interactive args
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=0 "$LAUNCHER")"
assert_eq "default interactive args" "--model|gemini-4-neon-high|--dangerously-skip-permissions" "$out"

# NEON_EFFORT alone maps to gemini-4-neon-<level> without conflicting --effort flag
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_EFFORT=xhigh NEON_KEYRING_FIX=0 "$LAUNCHER")"
assert_eq "NEON_EFFORT alone maps to gemini-4-neon-xhigh" "--model|gemini-4-neon-xhigh|--dangerously-skip-permissions" "$out"

# Matching NEON_MODEL + NEON_EFFORT succeeds cleanly without redundant --effort
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_MODEL=gemini-4-neon-xhigh NEON_EFFORT=xhigh NEON_YOLO=0 NEON_MODE=plan NEON_SANDBOX=1 NEON_KEYRING_FIX=0 "$LAUNCHER")"
assert_eq "matching NEON_MODEL + NEON_EFFORT + no-yolo + mode + sandbox" "--model|gemini-4-neon-xhigh|--sandbox|--mode|plan" "$out"

# Conflicting NEON_MODEL + NEON_EFFORT exits 2 before launching agy
assert_rc "conflicting NEON_MODEL + NEON_EFFORT exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_MODEL=gemini-4-neon-high NEON_EFFORT=xhigh NEON_KEYRING_FIX=0 "$LAUNCHER"

# Invalid env values exit 2
assert_rc "invalid NEON_YOLO exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_YOLO=yes "$LAUNCHER"
assert_rc "invalid NEON_MODE exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_MODE=bogus "$LAUNCHER"
assert_rc "invalid NEON_SANDBOX exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_SANDBOX=2 "$LAUNCHER"
assert_rc "invalid NEON_EFFORT exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_EFFORT=max "$LAUNCHER"
assert_rc "invalid NEON_KEYRING_FIX exits 2" 2 env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=maybe "$LAUNCHER"

# Task text passed as -i "$*"
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=0 "$LAUNCHER" "fix tests/x.rs" "and report")"
assert_eq "task text passed to -i" "--model|gemini-4-neon-high|--dangerously-skip-permissions|-i|fix tests/x.rs and report" "$out"

# Resume flags pass through directly (NOT wrapped in -i)
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=0 "$LAUNCHER" --continue)"
assert_eq "--continue passes through" "--model|gemini-4-neon-high|--dangerously-skip-permissions|--continue" "$out"

out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=0 "$LAUNCHER" -r conv-123)"
assert_eq "-r <id> passes through" "--model|gemini-4-neon-high|--dangerously-skip-permissions|-r|conv-123" "$out"

# Raw passthrough after --
out="$(env -i HOME="$FAKE_HOME" PATH="$TMP/bin:/usr/bin:/bin" NEON_KEYRING_FIX=0 "$LAUNCHER" -- -p "one shot")"
assert_eq "-- passes raw agy args through" "--model|gemini-4-neon-high|--dangerously-skip-permissions|-p|one shot" "$out"

# 3. Validate programs.snippet.json, template, SKILL.md, README.md
python3 - "$SNIPPET" "$TEMPLATE" "$SKILL" "$README" <<'PY'
import json, re, sys

snippet_path, template_path, skill_path, readme_path = sys.argv[1:]

# JSON validation
data = json.load(open(snippet_path))
assert "programs" in data and "neon-worker" in data["programs"], "missing programs.neon-worker"
entry = data["programs"]["neon-worker"]
assert entry["run"] == ["neon-worker"], f"unexpected run: {entry['run']}"
assert entry["icon"] == "icons/antigravity.svg", f"expected built-in icon, got {entry['icon']}"
assert "fleet-workers" not in json.dumps(data), "custom fleet-workers path must not appear"

# Template frontmatter & body checks
tpl = open(template_path).read()
m = re.match(r"^---\n(.*?)\n---\n", tpl, re.S)
assert m, "templates/neon-worker.md missing YAML frontmatter"
fm = m.group(1)
for key in ("name:", "description:", "command:"):
    assert key in fm, f"template missing {key}"
assert "name: neon-worker" in fm
assert "command: neon-worker" in fm
assert 'hc send "$HC_TERMINAL_ID"' not in tpl, "template must not instruct worker to hc send its own $HC_TERMINAL_ID"

# SKILL.md checks
skill = open(skill_path).read()
assert re.match(r"^---\nname: antigravity-neon-herdr\ndescription:", skill), "SKILL.md frontmatter invalid"
assert "hc ls --table" not in skill, "broken flag hc ls --table still present"
assert "fleet-workers" not in skill, "custom icon path fleet-workers still present"
for lineno, line in enumerate(skill.splitlines(), 1):
    stripped = line.strip()
    if stripped.startswith("hc run ") and "--help" not in stripped:
        assert "--bg" in stripped, f"SKILL.md:{lineno} missing --bg: {stripped}"

# README.md checks
readme = open(readme_path).read()
for lineno, line in enumerate(readme.splitlines(), 1):
    stripped = line.strip()
    if stripped.startswith("hc run ") and "--help" not in stripped:
        assert "--bg" in stripped, f"README.md:{lineno} missing --bg: {stripped}"
print("STATIC_OK")
PY
assert_eq "JSON, template, SKILL.md, and README.md static checks" "0" "$?"

# 4. Optional isolated hc template discovery smoke test (never touches live hc session)
if command -v hc >/dev/null 2>&1; then
  HC_TMP="$TMP/hc"
  mkdir -p "$HC_TMP/cfg/herdr-core/templates" "$HC_TMP/data" "$HC_TMP/state" "$HC_TMP/run"
  cp "$TEMPLATE" "$HC_TMP/cfg/herdr-core/templates/neon-worker.md"
  SESS="neon-herdr-test-$$"
  if HC_SESSION="$SESS" XDG_CONFIG_HOME="$HC_TMP/cfg" XDG_DATA_HOME="$HC_TMP/data" \
     XDG_STATE_HOME="$HC_TMP/state" XDG_RUNTIME_DIR="$HC_TMP/run" hc templates | grep -Fq "neon-worker"; then
    printf 'PASS  hc templates discovers templates/neon-worker.md\n'
    PASS=$((PASS + 1))
  else
    printf 'FAIL  hc templates did not list neon-worker\n' >&2
    FAIL=$((FAIL + 1))
  fi
else
  printf 'SKIP  hc not installed; skipped isolated hc templates check\n'
fi

printf '\nSummary: %d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
