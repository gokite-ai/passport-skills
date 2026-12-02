#!/usr/bin/env bash
# Checks that the authenticate-user skill still documents the pairing sign-in.
#
# Why: the skill sets the real number of emails, codes, redirects and tabs a CLI
# user pays to sign in (docs/login-step-counts.md). An edit that drops the
# browser path or the pairing path, or that goes back to promising an emailed
# code, quietly puts those counts back up without failing the rest of
# validate.sh or the markdown lint.
#
# What it checks, and why that shape: the skill names the forbidden commands in
# order to forbid them, so a plain substring search cannot tell a live recipe
# from a prohibition. These checks read the fenced command blocks instead -- the
# blocks whose first line starts a kpass invocation, which are the only lines an
# agent runs -- and the allowed-tools list, which is the gate the host enforces.
# Prose is checked only in docs/login-step-counts.md, where a mention of a
# forbidden command has to be a denial.
#
# Usage: bash scripts/check-login-flow.sh
# Exit codes:
#   0  Every check passed
#   1  One or more checks failed
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SKILL="$REPO_ROOT/authenticate-user/SKILL.md"
COMMANDS="$REPO_ROOT/authenticate-user/references/commands.md"
EXAMPLES="$REPO_ROOT/authenticate-user/references/examples.md"
COUNTS="$REPO_ROOT/docs/login-step-counts.md"
ERRORS=0

# The commands the sign-in flow runs, and the ones it must never hand an agent.
FORBIDDEN=("login init" "login verify" "kpass signup" "KPASS_LOGIN_CODE" "KPASS_SIGNUP_CODE")

echo "==> Checking the authenticate-user login flow"
echo ""

fail() {
  echo "  FAIL: $1"
  ERRORS=$((ERRORS + 1))
}

require_file() {
  if [[ ! -f "$1" ]]; then
    fail "missing file: ${1#"$REPO_ROOT"/}"
    return 1
  fi
}

# Prints "<line>:<text>" for every line inside a fenced block that opens with a
# kpass invocation. A block whose first line is `{` is a JSON response, not a
# command, so a stale hint quoted from the CLI is not mistaken for a recipe.
command_lines() {
  awk '
    /^```/ { inblock = !inblock; if (inblock) { first = 1; emit = 0 }; next }
    !inblock { next }
    first && $0 ~ /^[[:space:]]*$/ { next }
    first {
      first = 0
      emit = ($0 ~ /^(kpass |KPASS_|bash )/) ? 1 : 0
    }
    emit { print FNR ":" $0 }
  ' "$1"
}

commands_must_contain() {
  local file="$1" needle="$2"
  if command_lines "$file" | grep -qF -- "$needle"; then
    echo "  [OK] ${file#"$REPO_ROOT"/} runs '$needle'"
  else
    fail "${file#"$REPO_ROOT"/} no longer runs '$needle'"
  fi
}

commands_must_not_contain() {
  local file="$1" needle="$2" hit
  hit=$(command_lines "$file" | grep -nF -- "$needle" | head -1 || true)
  if [[ -z "$hit" ]]; then
    echo "  [OK] ${file#"$REPO_ROOT"/} runs no '$needle'"
  else
    fail "${file#"$REPO_ROOT"/} has '$needle' in a command block: ${hit#*:}"
  fi
}

must_contain() {
  local file="$1" needle="$2"
  if grep -qF -- "$needle" "$file"; then
    echo "  [OK] ${file#"$REPO_ROOT"/} names '$needle'"
  else
    fail "${file#"$REPO_ROOT"/} no longer names '$needle'"
  fi
}

# A wildcard over the whole login group hands back `login init` and `login
# verify`, which the flow forbids, so the kpass entries are listed one by one
# and compared as a set. A ticket that adds a command updates both.
allowed_tools_are_exact() {
  local declared expected
  declared=$(awk '
    /^allowed-tools:/ { inlist = 1; next }
    inlist && /^[^ -]/ { inlist = 0 }
    inlist && /kpass/ { print }
  ' "$SKILL" | sort)
  expected=$(sort <<'LIST'
  - "Bash(kpass allowance status*)"
  - "Bash(kpass login --output json)"
  - "Bash(kpass login pair*)"
  - "Bash(kpass login status*)"
  - "Bash(kpass logout*)"
  - "Bash(kpass me*)"
LIST
)
  if [[ "$declared" == "$expected" ]]; then
    echo "  [OK] authenticate-user/SKILL.md allows exactly the six kpass commands the flow runs"
  else
    fail "authenticate-user/SKILL.md allowed-tools has drifted from the six kpass commands the flow runs"
    diff <(printf '%s\n' "$expected") <(printf '%s\n' "$declared") | sed 's/^/        /' || true
  fi
}

# The never-runs list is the agent's only warning before the host refuses the
# command, so each forbidden command has to still be named there. The wording is
# free; only the command name is checked.
never_runs_list_names() {
  local needle="$1" section
  section=$(awk '
    /^## Commands This Skill Never Runs/ { inside = 1; next }
    inside && /^## / { inside = 0 }
    inside { print }
  ' "$SKILL")
  if grep -qF -- "$needle" <<<"$section"; then
    echo "  [OK] the never-runs list still names '$needle'"
  else
    fail "the never-runs list in authenticate-user/SKILL.md no longer names '$needle'"
  fi
}

# An agent reads the skill top to bottom, so the browser path has to be the
# first one it meets: it costs the user one click where pairing costs a code.
browser_path_comes_first() {
  local browser pairing
  browser=$(command_lines "$SKILL" | grep -F 'kpass login status' | head -1 | cut -d: -f1 || true)
  pairing=$(command_lines "$SKILL" | grep -F 'kpass login pair' | head -1 | cut -d: -f1 || true)
  if [[ -z "$browser" || -z "$pairing" ]]; then
    fail "authenticate-user/SKILL.md is missing the browser path or the pairing path"
  elif [[ "$browser" -lt "$pairing" ]]; then
    echo "  [OK] the browser path (line $browser) comes before pairing (line $pairing)"
  else
    fail "pairing (line $pairing) comes before the browser path (line $browser)"
  fi
}

# Prose names these commands all over the flow, always to rule them out, so the
# rule here is polarity: a line outside a fence may name one only alongside a
# word that denies it. Lines inside fences are the command and response blocks,
# which the checks above cover, including the one `kpass me` hint the skill
# quotes from the CLI in order to tell an agent to ignore it.
mentions_are_denials() {
  local file="$1" offenders
  offenders=$(awk '
    /^```/ { inblock = !inblock; next }
    inblock { next }
    !/login init|login verify|kpass signup|signup init|signup exchange|KPASS_LOGIN_CODE|KPASS_SIGNUP_CODE/ { next }
    /never|Never|[Dd]o not|does not|is not|are not|cannot|n.t |[Ii]gnore|unless|forbid|[Nn]o |NOT / { next }
    { print FNR ": " $0 }
  ' "$file")
  if [[ -z "$offenders" ]]; then
    echo "  [OK] ${file#"$REPO_ROOT"/} names the emailed-code commands only to deny them"
  else
    fail "${file#"$REPO_ROOT"/} names an emailed-code command without denying it"
    printf '%s\n' "$offenders" | sed 's/^/        /'
  fi
}

if require_file "$SKILL"; then
  commands_must_contain "$SKILL" "kpass login --output json"
  commands_must_contain "$SKILL" "kpass login status --wait 50 --output json"
  commands_must_contain "$SKILL" "kpass login pair --code <CODE> --output json"
  for needle in "${FORBIDDEN[@]}"; do
    commands_must_not_contain "$SKILL" "$needle"
  done
  must_contain "$SKILL" "enter_pairing_code"
  # The never-runs list is the agent's only warning for a command the host would
  # refuse anyway, so losing the section is a regression of its own.
  must_contain "$SKILL" "## Commands This Skill Never Runs"
  never_runs_list_names "login init"
  never_runs_list_names "login verify"
  never_runs_list_names "kpass signup"
  mentions_are_denials "$SKILL"
  allowed_tools_are_exact
  browser_path_comes_first
fi

# The references are read as often as the skill body, so an emailed-code recipe
# surviving in either one is as good as leaving it in the flow.
if require_file "$COMMANDS"; then
  commands_must_contain "$COMMANDS" "kpass login pair --code <CODE> --output json"
  for needle in "${FORBIDDEN[@]}"; do
    commands_must_not_contain "$COMMANDS" "$needle"
  done
  must_contain "$COMMANDS" "enter_pairing_code"
  mentions_are_denials "$COMMANDS"
fi

if require_file "$EXAMPLES"; then
  commands_must_contain "$EXAMPLES" "kpass login pair --code"
  for needle in "${FORBIDDEN[@]}"; do
    commands_must_not_contain "$EXAMPLES" "$needle"
  done
  must_contain "$EXAMPLES" "enter_pairing_code"
  mentions_are_denials "$EXAMPLES"
fi

if require_file "$COUNTS"; then
  must_contain "$COUNTS" "kpass login pair"
  mentions_are_denials "$COUNTS"
fi

echo ""
if [[ "$ERRORS" -gt 0 ]]; then
  echo "FAILED: $ERRORS error(s) found"
  exit 1
fi
echo "PASSED: All checks passed"
