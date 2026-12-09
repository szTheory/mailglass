#!/usr/bin/env bash
# Offline test for ci_audit_annotate.sh: annotation on failure, exit code kept,
# silence on success.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
work="$(mktemp -d "${TMPDIR:-/tmp}/ci-audit-annotate-test.XXXXXX")"
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/mailglass_admin"
printf '%s\n' '%{' '  "plug": {:hex, :plug, "1.20.3", "abc", [:mix], [], "hexpm", "def"},' '}' > "$work/mailglass_admin/mix.lock"
cat > "$work/fail.sh" <<'EOS'
echo "Delivery blocked (mailglass_admin): plug GHSA-qj4r-jh2r-rw3f"
exit 3
EOS
cat > "$work/ok.sh" <<'EOS'
echo "all findings accepted."
EOS

set +e
out="$(cd "$work" && bash "$here/ci_audit_annotate.sh" "Hex Audit" bash fail.sh)"
rc=$?
set -e
[ "$rc" -eq 3 ] || { echo "FAIL: exit code $rc, want 3" >&2; exit 1; }
[ "$(printf '%s\n' "$out" | grep -c '^::error title=Hex Audit failed::')" -eq 1 ] || { echo "FAIL: want exactly one annotation" >&2; exit 1; }
printf '%s\n' "$out" | grep -F 'plug 1.20.3 GHSA-qj4r-jh2r-rw3f (mailglass_admin)' >/dev/null || { echo "FAIL: package/version/id missing" >&2; exit 1; }
printf '%s\n' "$out" | grep -F 'chore(deps)' >/dev/null || { echo "FAIL: fix hint missing" >&2; exit 1; }

out="$(cd "$work" && bash "$here/ci_audit_annotate.sh" "Hex Audit" bash ok.sh)"
printf '%s\n' "$out" | grep -q '^::error' && { echo "FAIL: annotation on success" >&2; exit 1; }
echo "ci_audit_annotate: ok"
