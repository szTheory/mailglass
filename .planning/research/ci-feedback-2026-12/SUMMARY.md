# CI feedback and release friction, 2026-12 (record)

Persisted from the 2026-12-03..10 reconcile so it is not regenerated. Facts below were each verified against runs or reproduced locally.

## Shipped

- Dependabot grouping across five Mix directories plus a 3-day cooldown (#347).
- Advisory heavy lanes wait on `hex_audit`; Playwright cache; `ci_audit_annotate.sh` turns advisory/drift reds into annotations (#347).
- `_build` cache for five jobs, with a contract test that keeps it off the no-optional-deps/warnings/trust lanes (#353).
- `ci_lock_annotate.sh` around every `mix deps.get --check-locked` step (#354).
- Release-PR churn classifier, nightly `dep-drift.yml` canary that keeps one `ci-drift` issue (#355).
- post-publish-smoke: align the runner lock to the disposable host's resolved versions, helper fetched from the workflow commit (#350, #351). First clean smoke run on 2.8.0.
- Manual `hex-publish` approval removed (#359; owner decision 2026-12-10).
- Test databases honor `POSTGRES_PORT` then `PGPORT` (#358).

## Lessons worth keeping

- **A lock entry written without the package fetched has an empty manager list** (`[]` instead of `[:make, :rebar3]`, seen on ranch, boundary, floki, makeup, swoosh). A fresh checkout passes `mix deps.get --check-locked`, but CI's cached `deps/` does not: Mix rewrites the entry when it must update the dependency, so the check fails on CI only. Reproduce by running `mix deps.get` on `main`, switching to the branch, then `--check-locked`. Regenerate the lock from a stale deps state.
- Dependabot can propose an inconsistent pair across directories (host_app: ecto_sql 3.15.0 with ecto 3.14.3). Rebuild the batch yourself rather than rebasing it.
- `gh run rerun --failed` is refused while the run is still in progress; wait for completion first.
- Version sentinels pin locked versions in `storybook-hooks.spec.js` and `scripts/check_phase174_evidence.cjs` (+ test); update them with any LiveView or phoenix_storybook bump.

## Landed after the first pass

- Core Deterministic suite in two ExUnit partitions on one runner and Postgres (#363). Local serial 534s vs 335s partitioned; hosted job 8m04s. Required job id/name unchanged, aggregate unchanged, coverage proven by count (2502 serial vs 2508 partitioned, the 6 new tests).
- Operator Browser Gate sharded `--shard=N/M` into parallel jobs, advisory lane (#364). About 59% of serial per slowest shard.
- repo-hygiene fixed: the checker still looked for `publish-core` skip conditions removed in #203 (#362). PR Title action replaced by an inline check because every `pull_request_target` run had been `startup_failure` since 2026-12-03 with no cause found; confirm on the first PR after #362.

## Lessons from partitioning

- Partitions expose hidden coupling between test files: a direct remote call to a module that `setup` loads at runtime warns at compile time unless some sibling file loads it first, and `--warnings-as-errors` then aborts a partition (#365). Use `apply/3` for runtime-loaded modules.
- Two Mix processes contend for the `_build` lock much more often once partitions run concurrently; Mix prints "Waiting for lock on the build directory" into captured stdout. Script tests that decode JSON from a `mix run` script use `Mailglass.TestSupport.MixLockNotice.strip/1` (#366).
- A lockfile refresh that touches demo_app can regress the advisory Demo Browser Evidence lane without any spec failing (the 320px fidelity check measures screenshot width): check that lane before calling a deps PR done.
