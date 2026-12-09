#!/usr/bin/env bash
# Run a dependency-audit command and, only when it fails, add ONE GitHub
# `::error title=` annotation naming each blocking package, its locked
# version and the advisory id, with the fix hint. Output, exit code and the
# calling step/job names are unchanged: this is a failure summary, not a gate.
#
#   scripts/ci_audit_annotate.sh "Hex Audit" mix mailglass.audit --kind hex
#
# Input lines come from `mix mailglass.audit` (dev/mix/tasks/mailglass.audit.ex):
#   Delivery blocked: <pkg> <advisory-id>
#   Delivery blocked (<dir>): <pkg> <advisory-id>
# The version is read from <dir>/mix.lock (the audit scans ., mailglass_admin
# and mailglass_inbound). Any other "Delivery blocked" line is quoted as-is.
set -uo pipefail

title="${1:?usage: ci_audit_annotate.sh <title> <command...>}"
shift

out="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ci-audit-annotate.XXXXXX")"
trap 'rm -f "$out"' EXIT

"$@" 2>&1 | tee "$out"
rc="${PIPESTATUS[0]}"

if [ "$rc" -ne 0 ]; then
  findings=()
  while IFS= read -r line; do
    if [[ "$line" =~ ^Delivery\ blocked(\ \(([^\)]+)\))?:\ ([A-Za-z0-9_]+)\ ([A-Za-z0-9._:-]+)$ ]]; then
      dir="${BASH_REMATCH[2]:-.}"
      pkg="${BASH_REMATCH[3]}"
      id="${BASH_REMATCH[4]}"
      version="unknown"
      if [ -f "$dir/mix.lock" ]; then
        found="$(sed -n -E "s/^ *\"${pkg}\": \{:hex, :${pkg}, \"([^\"]+)\".*/\1/p" "$dir/mix.lock" | head -n 1)"
        [ -n "$found" ] && version="$found"
      fi
      findings+=("${pkg} ${version} ${id} (${dir})")
    elif [[ "$line" == "Delivery blocked"* ]]; then
      findings+=("${line}")
    fi
  done < "$out"

  if [ "${#findings[@]}" -eq 0 ]; then
    findings+=("no parsed finding; see the step log")
  fi

  summary=""
  for f in "${findings[@]:0:5}"; do
    summary="${summary:+$summary; }$f"
  done
  [ "${#findings[@]}" -gt 5 ] && summary="$summary; +$((${#findings[@]} - 5)) more"

  hint="Fix: bump the package with a chore(deps) commit in the affected lock (root, mailglass_admin, mailglass_inbound, reference/demo_app), or record a reviewed accepted-advisory entry."
  msg="${summary}. ${hint}"
  msg="${msg//'%'/%25}"
  msg="${msg//$'\r'/%0D}"
  msg="${msg//$'\n'/%0A}"
  echo "::error title=${title} failed::${msg}"
fi

exit "$rc"
