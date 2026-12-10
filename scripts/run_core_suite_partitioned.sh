#!/usr/bin/env bash
# Runs the complete root suite as N parallel `mix test --partitions N` shards on
# one runner and one Postgres, then checks the executed floor and skipped
# ceiling against the MERGED counts (Mailglass.TestSupport.SuiteFloor).
#
# Not a narrowing: no directory filter, no --exclude/--only, no --seed. Every
# test module lands in exactly one partition. Each shard gets its own database
# (config/test.exs appends MIX_TEST_PARTITION), its own timeout-evidence file
# and its own suite-floor report. A shard that fails, crashes, or never reports
# its counts fails this script.
set -uo pipefail

PARTITIONS="${CORE_SUITE_PARTITIONS:-2}"
FLOOR_DIR="${MAILGLASS_SUITE_FLOOR_DIR:-tmp/suite-floor}"
LOG_DIR="${CORE_SUITE_LOG_DIR:-tmp/partition-logs}"
EVIDENCE_PATH="${MAILGLASS_TIMEOUT_EVIDENCE_PATH:-}"

rm -rf "$FLOOR_DIR" "$LOG_DIR"
mkdir -p "$FLOOR_DIR" "$LOG_DIR"

for n in $(seq 1 "$PARTITIONS"); do
  MIX_TEST_PARTITION="$n" mix ecto.create -r Mailglass.TestRepo --quiet || exit 1
done

pids=()
for n in $(seq 1 "$PARTITIONS"); do
  (
    export MIX_TEST_PARTITION="$n"
    export MAILGLASS_SUITE_FLOOR_PARTITIONS="$PARTITIONS"
    export MAILGLASS_SUITE_FLOOR_DIR="$FLOOR_DIR"
    if [ -n "$EVIDENCE_PATH" ]; then
      export MAILGLASS_TIMEOUT_EVIDENCE_PATH="${EVIDENCE_PATH%.ndjson}-$n.ndjson"
      export MAILGLASS_TIMEOUT_EVIDENCE_COMMAND="mix test --warnings-as-errors --partitions $PARTITIONS (partition $n)"
    fi
    exec mix test --warnings-as-errors --partitions "$PARTITIONS"
  ) >"$LOG_DIR/partition-$n.log" 2>&1 &
  pids+=("$!")
done

status=0
for i in "${!pids[@]}"; do
  n=$((i + 1))
  if ! wait "${pids[$i]}"; then
    echo "partition $n FAILED"
    status=1
  fi
done

for n in $(seq 1 "$PARTITIONS"); do
  echo "::group::partition $n/$PARTITIONS output"
  cat "$LOG_DIR/partition-$n.log"
  echo "::endgroup::"
done

# One evidence file at the path the failure-only upload step reads.
if [ -n "$EVIDENCE_PATH" ]; then
  : >"$EVIDENCE_PATH"
  for n in $(seq 1 "$PARTITIONS"); do
    cat "${EVIDENCE_PATH%.ndjson}-$n.ndjson" >>"$EVIDENCE_PATH" 2>/dev/null || true
  done
fi

if [ "$status" -ne 0 ]; then
  exit 1
fi

mix run --no-start -e "Mailglass.TestSupport.SuiteFloor.merge_and_enforce!(\"$FLOOR_DIR\", $PARTITIONS)"
