#!/usr/bin/env bash
# Offline test for ci_lock_annotate.sh: annotation on failure, exit code kept,
# silence on success.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ci-lock-annotate-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/mailglass_inbound"
cat > "$work/fail.sh" <<'EOS'
echo "Resolving Hex dependencies..."
echo "Unchecked dependencies for environment dev:"
echo "* plug (Hex package)"
echo "  the dependency is out of date"
exit 4
EOS
echo 'echo "All dependencies are up to date"' > "$work/ok.sh"

set +e
out="$(cd "$work/mailglass_inbound" && GITHUB_WORKSPACE="$work" bash "$here/ci_lock_annotate.sh" bash ../fail.sh)"
rc=$?
set -e
[ "$rc" -eq 4 ] || { echo "FAIL: exit code $rc, want 4" >&2; exit 1; }
[ "$(printf '%s\n' "$out" | grep -c '^::error title=Dependency lock check failed (mailglass_inbound)::')" -eq 1 ] || { echo "FAIL: want exactly one annotation" >&2; exit 1; }
printf '%s\n' "$out" | grep -F 'out of date' | grep -F '::error' >/dev/null || { echo "FAIL: mix detail missing" >&2; exit 1; }
printf '%s\n' "$out" | grep -F 'chore(deps)' >/dev/null || { echo "FAIL: fix hint missing" >&2; exit 1; }

out="$(cd "$work" && bash "$here/ci_lock_annotate.sh" bash ok.sh)"
printf '%s\n' "$out" | grep -q '^::error' && { echo "FAIL: annotation on success" >&2; exit 1; }
echo "ci_lock_annotate: ok"
