#!/usr/bin/env bash
# validate.sh — one-shot verification for Apex work produced by this skill.
# Runs Salesforce Code Analyzer and Apex tests against the project in the current
# directory, plus markdownlint when (and only when) the project defines a config.
# Every step degrades to "unavailable: <reason>" instead of aborting, so a missing
# tool or unconnected org never hides the other results.
#
# Usage (run from your sfdx project root):
#   /path/to/skills/apex-development/scripts/validate.sh [--target <path>] [--org <alias>] [--tests <ClassNames>]
#
#   --target  path to analyze for the analyzer step      (default: force-app)
#   --org     org alias for test execution               (default: the default org)
#   --tests   comma-separated test classes               (default: local tests)
#
# Exit code: 0 when nothing actionable was found, 1 when any step reported failures.

set -uo pipefail

TARGET="force-app"
ORG=""
TESTS=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --target) TARGET="${2:-}"; shift 2 ;;
    --org)    ORG="${2:-}"; shift 2 ;;
    --tests)  TESTS="${2:-}"; shift 2 ;;
    *) echo "Unknown argument: $1" >&2; exit 2 ;;
  esac
done

analyzer_line="run_code_analyzer=unavailable: not attempted"
testing_line="test_execution=unavailable: not attempted"
lint_line="markdownlint=unavailable: no project markdown config"
status=0
have() { command -v "$1" >/dev/null 2>&1; }
# Treat environment/setup problems as "unavailable", not "FAIL".
is_setup_error() { grep -iqE 'no default (org|environment)|not authoriz|no org|requires a (salesforce dx )?project|no authorization'; }

# 1) Static analysis -----------------------------------------------------------
if have sf && sf code-analyzer --help >/dev/null 2>&1; then
  if out="$(sf code-analyzer run --target "$TARGET" 2>&1)"; then
    sev=$(printf '%s\n' "$out" | grep -ciE 'sev(erity)?[[:space:]:=]*[012]\b' || true)
    if [[ "$sev" -gt 0 ]]; then
      analyzer_line="run_code_analyzer=FAIL: $sev high-severity (sev0-2) violation(s) — see output above"
      status=1
    else
      analyzer_line="run_code_analyzer=PASS: no sev0-2 violations"
    fi
    printf '%s\n' "$out"
  else
    if printf '%s\n' "$out" | is_setup_error; then
      analyzer_line="run_code_analyzer=unavailable: project/setup not ready"
    else
      analyzer_line="run_code_analyzer=unavailable: 'sf code-analyzer run' errored"
    fi
  fi
elif have sf; then
  analyzer_line="run_code_analyzer=unavailable: code-analyzer plugin not installed (sf plugins install code-analyzer)"
else
  analyzer_line="run_code_analyzer=unavailable: sf CLI not installed"
fi

# 2) Apex tests ----------------------------------------------------------------
if have sf; then
  cmd=(sf apex run test --result-format human --code-coverage --wait 30)
  [[ -n "$ORG" ]] && cmd+=(--target-org "$ORG")
  if [[ -n "$TESTS" ]]; then cmd+=(--tests "$TESTS"); else cmd+=(--test-level RunLocalTests); fi
  if out="$("${cmd[@]}" 2>&1)"; then
    testing_line="test_execution=PASS: $(printf '%s\n' "$out" | grep -iE 'pass|coverage' | tail -2 | tr '\n' ' ')"
    printf '%s\n' "$out"
  elif printf '%s\n' "$out" | is_setup_error; then
    testing_line="test_execution=unavailable: no connected org / not in a project"
  else
    testing_line="test_execution=FAIL: see output above"
    printf '%s\n' "$out"
    status=1
  fi
else
  testing_line="test_execution=unavailable: sf CLI not installed"
fi

# 3) Markdown lint — only when the project defines a config (no imposed defaults) -
md_config=""
dir="$PWD"
while [[ "$dir" != "/" ]]; do
  for f in .markdownlint.jsonc .markdownlint.json .markdownlint.yaml .markdownlint-cli2.jsonc; do
    [[ -f "$dir/$f" ]] && { md_config="$dir/$f"; break 2; }
  done
  dir="$(dirname "$dir")"
done
if [[ -n "$md_config" ]] && have npx; then
  if out="$(npx --yes markdownlint-cli2 --config "$md_config" "**/*.md" "!**/node_modules/**" 2>&1)"; then
    lint_line="markdownlint=PASS: clean"
  else
    n=$(printf '%s\n' "$out" | grep -cE ' MD0' || true)
    lint_line="markdownlint=FAIL: $n issue(s)"
    printf '%s\n' "$out" | grep -E ' MD0' || true
    status=1
  fi
elif [[ -n "$md_config" ]]; then
  lint_line="markdownlint=unavailable: npx not installed"
fi

# Report -----------------------------------------------------------------------
echo
echo "----- validation report -----"
echo "Analyzer: $analyzer_line"
echo "Testing:  $testing_line"
echo "Lint:     $lint_line"
exit "$status"
