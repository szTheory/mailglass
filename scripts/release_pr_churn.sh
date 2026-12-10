#!/usr/bin/env bash
# Classify a pull request as release-please "version/changelog churn only".
#
# release-please rebuilds its `chore: release main` PR every day, rewriting the
# changelog date even when nothing else moved. Running the full CI matrix and
# the Advisory Matrix on that is pure cost: the same tree is judged for real
# on the merge commit (the tagged SHA), where `publish-hex.yml`'s
# `ensure-live-ci-runs` dispatches ci.yml and advisory-matrix.yml on the tag
# and `gate-ci-green` requires them green.
#
# Prints `true` only when ALL of these hold, otherwise `false` (fail closed):
#   - the event is a pull_request
#   - the head branch is exactly release-please--branches--main
#   - the head repository is this repository (never a fork)
#   - the diff is non-empty and every changed file is on the allowlist
#   - every changed line in a mix.exs is the `@version "X.Y.Z"` literal
#
# Pin/README syncs and publish summaries are deliberately NOT on the allowlist:
# docs_contract_test and the stability contracts must still judge those.
#
# Env: EVENT_NAME HEAD_REF HEAD_REPO BASE_REPO BASE_SHA HEAD_SHA
set -uo pipefail

RELEASE_BRANCH="release-please--branches--main"
ALLOWED_FILES=(
  ".release-please-manifest.json"
  "CHANGELOG.md"
  "mailglass_admin/CHANGELOG.md"
  "mailglass_inbound/CHANGELOG.md"
  "mix.exs"
  "mailglass_admin/mix.exs"
  "mailglass_inbound/mix.exs"
)

classify() {
  [ "${EVENT_NAME:-}" = "pull_request" ] || return 1
  [ "${HEAD_REF:-}" = "$RELEASE_BRANCH" ] || return 1
  [ -n "${HEAD_REPO:-}" ] && [ "${HEAD_REPO:-}" = "${BASE_REPO:-x}" ] || return 1
  [ -n "${BASE_SHA:-}" ] && [ -n "${HEAD_SHA:-}" ] || return 1

  local changed
  changed="$(git diff --name-only "${BASE_SHA}...${HEAD_SHA}" 2>/dev/null)" || return 1
  [ -n "$changed" ] || return 1

  local file allowed a
  while IFS= read -r file; do
    allowed=false
    for a in "${ALLOWED_FILES[@]}"; do
      [ "$file" = "$a" ] && allowed=true
    done
    "$allowed" || return 1

    case "$file" in
      *mix.exs)
        local other
        other="$(git diff -U0 "${BASE_SHA}...${HEAD_SHA}" -- "$file" 2>/dev/null \
          | grep -E '^[+-]' | grep -vE '^(\+\+\+|---)' \
          | grep -vE '^[+-][[:space:]]*@version "[0-9]+\.[0-9]+\.[0-9]+"[[:space:]]*$')" || true
        [ -z "$other" ] || return 1
        ;;
    esac
  done <<<"$changed"
  return 0
}

if classify; then
  echo true
else
  echo false
fi
