#!/usr/bin/env bash
# Run `mix deps.get --check-locked` (or any command) and, only when it fails,
# add ONE GitHub `::error title=` annotation with the app directory, the
# first lines of the Mix error and the fix hint, so the cause is on the run
# summary seconds after the job fails. Output, exit code and the calling
# step/job names are unchanged: this is a failure summary, not a gate.
#
#   scripts/ci_lock_annotate.sh mix deps.get --check-locked
#
# Companion to scripts/ci_audit_annotate.sh (Hex/Deps Audit findings).
set -uo pipefail

[ "$#" -ge 1 ] || { echo "usage: ci_lock_annotate.sh <command...>" >&2; exit 2; }

out="$(mktemp "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/ci-lock-annotate.XXXXXX")"
trap 'rm -f "$out"' EXIT

"$@" 2>&1 | tee "$out"
rc="${PIPESTATUS[0]}"

if [ "$rc" -ne 0 ]; then
  dir="."
  here="$(pwd -P)"
  root="$(cd "${GITHUB_WORKSPACE:-.}" 2>/dev/null && pwd -P || echo "$here")"
  if [ "$here" != "$root" ]; then
    dir="${here#"$root"/}"
  fi

  detail="$(grep -E -i 'out of date|unchecked|mismatch|resolution failed|conflict|not available|\*\* \(' "$out" | sed -E 's/^[[:space:]]+//' | head -n 3 | paste -sd ';' - | sed 's/;/; /g')"
  [ -n "$detail" ] || detail="$(grep -v '^[[:space:]]*$' "$out" | tail -n 2 | sed -E 's/^[[:space:]]+//' | paste -sd ';' - | sed 's/;/; /g')"
  [ -n "$detail" ] || detail="no output; see the step log"

  hint="Fix: run mix deps.get in ${dir}, then commit the updated mix.lock with a chore(deps) commit."
  msg="${detail}. ${hint}"
  msg="${msg//'%'/%25}"
  msg="${msg//$'\r'/%0D}"
  msg="${msg//$'\n'/%0A}"
  echo "::error title=Dependency lock check failed (${dir})::${msg}"
fi

exit "$rc"
