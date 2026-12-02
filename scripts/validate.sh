#!/usr/bin/env bash
# Validates the skill repository structure.
#
# Checks:
#   1. skills.json exists and is valid JSON
#   2. Every skill listed in skills.json has a non-empty SKILL.md
#   3. No orphan skill directories (directories with SKILL.md not in skills.json)
#   4. Every skill in skills.json carries the required fields
#   5. SKILL.md frontmatter parses and references/ links resolve
#   6. Skill groups are consistent with the groups map
#   7. setup.sh fallback version pins match skills.json
#   8. Every skill-bundled setup.sh is byte-identical to scripts/setup.sh
#   9. Every skill-bundled setup-ksearch.sh is byte-identical to scripts/setup-ksearch.sh
#  10. Every version_at_least copy passes the shared case table
#  11. The authenticate-user sign-in flow still documents browser approval and
#      pairing, and never an emailed code
#
# Usage: bash scripts/validate.sh
# Exit codes:
#   0  All checks passed
#   1  One or more checks failed
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SKILLS_JSON="$REPO_ROOT/skills.json"
ERRORS=0

echo "==> Validating skill repository structure"
echo ""

# ---- Check 1: skills.json exists and is valid JSON ----
if [[ ! -f "$SKILLS_JSON" ]]; then
  echo "FAIL: skills.json not found at $SKILLS_JSON"
  exit 1
fi

if ! node -e "JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'))" 2>/dev/null; then
  echo "FAIL: skills.json is not valid JSON"
  exit 1
fi

echo "  [OK] skills.json is valid JSON"

# ---- Check 2: Every skill in skills.json has a non-empty SKILL.md ----
SKILL_PATHS=$(node -e "
  const s = JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'));
  s.skills.forEach(sk => console.log(sk.slug + '|' + sk.path));
")

while IFS='|' read -r slug path; do
  FULL_PATH="$REPO_ROOT/$path"
  if [[ ! -f "$FULL_PATH" ]]; then
    echo "  FAIL: Skill '$slug' — file not found: $path"
    ERRORS=$((ERRORS + 1))
  elif [[ ! -s "$FULL_PATH" ]]; then
    echo "  FAIL: Skill '$slug' — file is empty: $path"
    ERRORS=$((ERRORS + 1))
  else
    echo "  [OK] $slug -> $path"
  fi
done <<< "$SKILL_PATHS"

# ---- Check 3: No orphan directories ----
REGISTERED_SLUGS=$(node -e "
  const s = JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'));
  s.skills.forEach(sk => console.log(sk.slug));
")

for dir in "$REPO_ROOT"/*/; do
  dir_name=$(basename "$dir")
  # Skip non-skill directories
  if [[ "$dir_name" == "scripts" || "$dir_name" == "node_modules" || "$dir_name" == ".github" || "$dir_name" == ".git" || "$dir_name" == ".idea" ]]; then
    continue
  fi
  if [[ -f "$dir/SKILL.md" ]]; then
    if ! echo "$REGISTERED_SLUGS" | grep -qx "$dir_name"; then
      echo "  WARN: Directory '$dir_name' has a SKILL.md but is not registered in skills.json"
      ERRORS=$((ERRORS + 1))
    fi
  fi
done

# ---- Check 4: Required fields in skills.json ----
MISSING_FIELDS=$(node -e "
  const s = JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'));
  const required = ['slug', 'name', 'description', 'path'];
  s.skills.forEach((sk, i) => {
    required.forEach(f => {
      if (!sk[f]) console.log('Skill index ' + i + ' missing field: ' + f);
    });
  });
")

if [[ -n "$MISSING_FIELDS" ]]; then
  echo ""
  while read -r line; do
    echo "  FAIL: $line"
    ERRORS=$((ERRORS + 1))
  done <<< "$MISSING_FIELDS"
fi

# ---- Check 5: SKILL.md frontmatter parses and references/ links resolve ----
if ! node "$REPO_ROOT/scripts/check-skill-content.js"; then
  ERRORS=$((ERRORS + 1))
fi

# ---- Check 6: skill groups are consistent ----
# skills.json's top-level "groups" map declares the known skill groups
# (currently only "user"). Every skill's "group" field (skills predating
# this field default to "user") must reference a group that actually exists,
# and every non-"user" group must have a backing directory -- the group's
# README.md lives there even before any skill does, so an agent researching
# what that group drives always finds real documentation, not a 404.
GROUP_ERRORS=$(node -e "
  const s = JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'));
  const groups = s.groups || {};
  const groupNames = new Set(Object.keys(groups));
  const lines = [];
  if (!groupNames.has('user')) {
    lines.push('groups map is missing the required \"user\" group');
  }
  s.skills.forEach(sk => {
    const group = sk.group || 'user';
    if (!groupNames.has(group)) {
      lines.push('Skill \'' + sk.slug + '\' references unknown group: ' + group);
    }
  });
  console.log(lines.join('\n'));
")

if [[ -n "$GROUP_ERRORS" ]]; then
  echo ""
  while IFS= read -r line; do
    echo "  FAIL: $line"
    ERRORS=$((ERRORS + 1))
  done <<< "$GROUP_ERRORS"
fi

GROUP_DIRS=$(node -e "
  const s = JSON.parse(require('fs').readFileSync('$SKILLS_JSON', 'utf8'));
  Object.keys(s.groups || {})
    .filter(name => name !== 'user')
    .forEach(name => console.log(name));
")

while IFS= read -r group; do
  [[ -z "$group" ]] && continue
  GROUP_DIR="$REPO_ROOT/$group"
  if [[ ! -d "$GROUP_DIR" ]]; then
    echo "  FAIL: group '$group' has no backing directory: $group/"
    ERRORS=$((ERRORS + 1))
  elif [[ ! -f "$GROUP_DIR/README.md" ]]; then
    echo "  FAIL: group '$group' directory is missing README.md: $group/README.md"
    ERRORS=$((ERRORS + 1))
  else
    echo "  [OK] group '$group' -> $group/README.md"
  fi
done <<< "$GROUP_DIRS"

echo "  [OK] skill groups are consistent"

# ---- Check 7: setup.sh fallback version pins match skills.json ----
# Skill-local setup.sh copies embed DEFAULT_MIN_KPASS_VERSION as the fallback for
# standalone installs where skills.json does not ship. A drifted fallback
# silently accepts a CLI older than the skills can drive.
#
# The FLOOR only. There used to be a ceiling here too, mirrored from
# max_cli_version, and it earned its removal: it gated nothing a user would
# notice — one line of --help text — while costing a seven-way duplication that
# had to be raised for every CLI release, and a hard upper-bound gate in
# passport-release that failed the bundle when it was not.
MIN_KPASS=$(node -e "console.log(JSON.parse(require('fs').readFileSync('$SKILLS_JSON','utf8')).min_kpass_version.split('-')[0])")

while IFS= read -r script; do
  s_min=$(grep -oE '^DEFAULT_MIN_KPASS_VERSION="[^"]*"' "$script" | cut -d'"' -f2 || true)
  rel="${script#"$REPO_ROOT"/}"
  if [[ -z "$s_min" ]]; then
    echo "  FAIL: $rel — missing DEFAULT_MIN_KPASS_VERSION pin"
    ERRORS=$((ERRORS + 1))
  elif [[ "$s_min" != "$MIN_KPASS" ]]; then
    echo "  FAIL: $rel — fallback floor ($s_min) drifted from skills.json ($MIN_KPASS)"
    ERRORS=$((ERRORS + 1))
  else
    echo "  [OK] $rel fallback floor matches skills.json"
  fi
done < <(find "$REPO_ROOT" -maxdepth 3 -name "setup.sh" -path "*/scripts/*" -not -path "*/node_modules/*" | grep -v "setup-ksearch")

# kagent check removed: min_kagent_version and setup-kagent.sh scripts no longer exist

# ---- Check 8: skill setup.sh copies are byte-identical to the shared source ----
# The copies exist because a standalone skill install has no shared library to
# source, not because they are allowed to differ. When they did, the installer
# hardening reached scripts/setup.sh alone and three skills kept piping an
# unvalidated URL into bash.
SETUP_SOURCE="$REPO_ROOT/scripts/setup.sh"

while IFS= read -r script; do
  [[ "$script" == "$SETUP_SOURCE" ]] && continue
  rel="${script#"$REPO_ROOT"/}"
  if cmp -s "$SETUP_SOURCE" "$script"; then
    echo "  [OK] $rel matches scripts/setup.sh"
  else
    echo "  FAIL: $rel differs from scripts/setup.sh (run bash scripts/sync-skill-setup.sh)"
    ERRORS=$((ERRORS + 1))
  fi
done < <(find "$REPO_ROOT" -maxdepth 3 -name "setup.sh" -path "*/scripts/*" -not -path "*/node_modules/*" | grep -v "setup-ksearch")

# ---- Check 9: skill setup-ksearch.sh copies are byte-identical to the shared source ----
# kite-discovery ships the only copy today. It kept piping an unvalidated URL
# into bash after scripts/setup-ksearch.sh grew the host allowlist and the
# download-to-file, because nothing compared the two.
KSEARCH_SOURCE="$REPO_ROOT/scripts/setup-ksearch.sh"

while IFS= read -r script; do
  [[ "$script" == "$KSEARCH_SOURCE" ]] && continue
  rel="${script#"$REPO_ROOT"/}"
  if cmp -s "$KSEARCH_SOURCE" "$script"; then
    echo "  [OK] $rel matches scripts/setup-ksearch.sh"
  else
    echo "  FAIL: $rel differs from scripts/setup-ksearch.sh (run bash scripts/sync-skill-setup.sh)"
    ERRORS=$((ERRORS + 1))
  fi
done < <(find "$REPO_ROOT" -maxdepth 3 -name "setup-ksearch.sh" -path "*/scripts/*" -not -path "*/node_modules/*")

# ---- Check 11: the authenticate-user sign-in flow ----
# The sign-in flow is prose, so nothing above would notice it going back to an
# emailed code or re-opening `login init` through an allowed-tools wildcard.
echo ""
if out=$(bash "$REPO_ROOT/scripts/check-login-flow.sh" 2>&1); then
  echo "  [OK] the authenticate-user sign-in flow still documents browser approval and pairing"
else
  printf '%s\n' "$out" | sed 's/^/  /'
  echo "  FAIL: the authenticate-user sign-in flow has drifted (run bash scripts/check-login-flow.sh)"
  ERRORS=$((ERRORS+1))
fi

# ---- Summary ----
echo ""
echo "Checking the version comparison copies..."
# The comparison is duplicated into each standalone setup script; this drives
# one case table through EVERY copy so no single copy can drift unnoticed.
if out=$(bash "$REPO_ROOT/scripts/test-version-compare.sh" 2>&1); then
  echo "  [OK] every version_at_least copy passes the shared case table"
else
  printf '%s\n' "$out" | sed 's/^/  /'
  echo "  FAIL: a version_at_least copy has drifted (scripts/test-version-compare.sh)"
  ERRORS=$((ERRORS+1))
fi

echo ""
if [[ "$ERRORS" -gt 0 ]]; then
  echo "FAILED: $ERRORS error(s) found"
  exit 1
else
  echo "PASSED: All checks passed"
  exit 0
fi
