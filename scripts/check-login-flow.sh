#!/usr/bin/env bash
# Checks that the authenticate-user skill still documents the pairing sign-in.
#
# Why: the skill sets the real number of emails, codes, redirects and tabs a CLI
# user pays to sign in (docs/login-step-counts.md). An edit that drops the
# browser path or the pairing path, or that goes back to promising an emailed
# code, quietly puts those counts back up without failing the rest of
# validate.sh or the markdown lint.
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

echo "==> Checking the authenticate-user login flow"
echo ""

require_file() {
  if [[ ! -f "$1" ]]; then
    echo "  FAIL: missing file: ${1#"$REPO_ROOT"/}"
    ERRORS=$((ERRORS + 1))
    return 1
  fi
}

must_contain() {
  local file="$1" needle="$2"
  if grep -qF -- "$needle" "$file"; then
    echo "  [OK] ${file#"$REPO_ROOT"/} names '$needle'"
  else
    echo "  FAIL: ${file#"$REPO_ROOT"/} no longer names '$needle'"
    ERRORS=$((ERRORS + 1))
  fi
}

must_not_contain() {
  local file="$1" needle="$2"
  if grep -qF -- "$needle" "$file"; then
    echo "  FAIL: ${file#"$REPO_ROOT"/} still says '$needle'"
    ERRORS=$((ERRORS + 1))
  else
    echo "  [OK] ${file#"$REPO_ROOT"/} does not say '$needle'"
  fi
}

# An agent reads the skill top to bottom, so the browser path has to be the
# first one it meets: it costs the user one click where pairing costs a code.
browser_path_comes_first() {
  local browser pairing
  browser=$(grep -n -m1 -E '^### Step 2' "$SKILL" | cut -d: -f1 || true)
  pairing=$(grep -n -m1 -E '^### Step 3' "$SKILL" | cut -d: -f1 || true)
  if [[ -z "$browser" || -z "$pairing" ]]; then
    echo "  FAIL: authenticate-user/SKILL.md is missing the Step 2 browser path or the Step 3 pairing path"
    ERRORS=$((ERRORS + 1))
  elif [[ "$browser" -lt "$pairing" ]]; then
    echo "  [OK] the browser path (line $browser) comes before pairing (line $pairing)"
  else
    echo "  FAIL: pairing (line $pairing) comes before the browser path (line $browser)"
    ERRORS=$((ERRORS + 1))
  fi
}

if require_file "$SKILL"; then
  must_contain "$SKILL" "kpass login --output json"
  must_contain "$SKILL" "kpass login status"
  must_contain "$SKILL" "enter_pairing_code"
  must_contain "$SKILL" "kpass login pair --code <CODE> --output json"
  # The allowed-tools list is the gate the host enforces. A wildcard over the
  # whole login group hands back `login init` and `login verify`, which the
  # flow forbids, so the three commands are listed one by one.
  must_contain "$SKILL" 'Bash(kpass login pair*)'
  must_not_contain "$SKILL" 'Bash(kpass login *)'
  must_not_contain "$SKILL" "sends both emails"
  must_not_contain "$SKILL" "login init --email"
  must_not_contain "$SKILL" "login verify --login-id"
  must_not_contain "$SKILL" "KPASS_LOGIN_CODE"
  must_not_contain "$SKILL" "KPASS_SIGNUP_CODE"
  browser_path_comes_first
fi

# The references are read as often as the skill body, so an emailed-code recipe
# surviving in either one is as good as leaving it in the flow.
if require_file "$COMMANDS"; then
  must_contain "$COMMANDS" "kpass login pair --code <CODE> --output json"
  # This file names the forbidden commands in order to forbid them, and quotes
  # one `kpass me` hint that still suggests `login init`, so what is banned is
  # the runnable form of the two commands no CLI response hands back.
  must_not_contain "$COMMANDS" "login verify --login-id"
  must_not_contain "$COMMANDS" "signup exchange --signup-id"
  must_not_contain "$COMMANDS" "KPASS_"
fi

if require_file "$EXAMPLES"; then
  must_contain "$EXAMPLES" "enter_pairing_code"
  must_not_contain "$EXAMPLES" "login init"
  must_not_contain "$EXAMPLES" "signup"
  must_not_contain "$EXAMPLES" "KPASS_"
fi

if require_file "$COUNTS"; then
  must_contain "$COUNTS" "New user, CLI, browser on the machine, to first spending approval"
  must_not_contain "$COUNTS" "the skill runs \`login init\`"
fi

echo ""
if [[ "$ERRORS" -gt 0 ]]; then
  echo "FAILED: $ERRORS error(s) found"
  exit 1
fi
echo "PASSED: All checks passed"
