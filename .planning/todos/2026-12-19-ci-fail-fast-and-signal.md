---
created: 2026-12-19
source: v2.12 PR #374 CI run 50580020490 (red on demo lock drift, mint retirement, static-analysis ledger, Dialyzer)
status: open
title: Fail-fast CI and per-surface cache/gate hygiene
area: ci-cd
priority: follow-up
related:
  - .planning/todos/2026-11-02-ci-path-aware-test-lanes.md
  - .planning/todos/2026-09-18-support-contract-admin-runs-suite-twice.md
---

# Fail-fast CI and per-surface cache/gate hygiene

## Evidence (run 50580020490, 2026-12-20)

- 27 jobs, 21 ran, 5 skipped; **52.0 runner-minutes**, **6m46s wall**.
- First real failure: **Support Contract Core at 39s**. The run still spent 6
  minutes on Dialyzer and 5+ minutes each on Installer Host Smoke, Mix Task
  Tests, Docs Warnings, Inbound Test, and Support Contract Admin.
- Longest jobs: Dialyzer 360s (includes a PLT rebuild after the lock refresh),
  Installer Host Smoke 353s, Mix Task Tests 319s, Docs Warnings 308s, Inbound
  Test 302s, Inbound Dialyzer 199s, Trust Lane Repo Head 196s, Support Contract
  Admin 186s.
- Every job declares `needs: [changes]` only, so nothing gates the expensive
  lanes on the fast, high-signal ones.
- Browser lanes (`operator_browser_shard`, `operator_browser_gate`,
  `demo_browser_evidence`, `preview_capture_advisory`,
  `trust_lane_clean_baseline`) declare `needs: [changes, hex_audit]`. Hex Audit
  failed on an upstream retirement (`mint 1.11.0`) with zero code change, which
  silently skipped every browser lane.
- Every cache key uses `hashFiles('**/mix.lock')`. Refreshing the demo lock (or
  any sibling lock) cold-cached the root deps and Dialyzer PLT.

## Findings, highest value first

1. **Gate expensive lanes behind fast gates.** Make Dialyzer, Inbound Dialyzer,
   Installer Host Smoke, Installer Golden Gate, Mix Task Tests, Docs Warnings,
   Inbound Test, Support Contract Admin and Trust Lane Repo Head depend on a
   preflight set (Format, Credo, Support Contract Core, Core Deterministic,
   lock check). Estimated: red runs stop at ~3 minutes instead of 6m46s and save
   roughly 40 runner-minutes; green runs add ~2.5 minutes of wall time but no
   runner-minutes. A cancel-on-failure job is the alternative if the green-path
   wall cost is unacceptable.
2. **Decouple browser lanes from `hex_audit`.** Change their `needs` to
   `[changes]` (or a code/UI surface flag). Upstream advisory drift must not
   skip browser evidence.
3. **Stop making upstream drift a required red.** Hex Audit reds with zero
   commits when Hex retires a package (today: `mint 1.11.0`, plus the
   `phoenix_live_view` and `postgrex` advisories). Options: required only on
   lock changes plus a daily schedule; or advisory with a reviewed
   accepted-advisory ledger. Keep the security signal, remove the false red.
4. **Per-package cache keys.** Use the root `mix.lock` for root jobs, the inbound
   lock for inbound jobs, the demo lock for demo jobs, and the host lock for the
   host job, instead of `**/mix.lock` everywhere. Today's four-lock refresh
   invalidated every cache and forced a 6-minute Dialyzer PLT rebuild.
5. **Merge the tiny setup jobs.** Format (19s), Design System Conformance (7s),
   Branch Protection Advisory (9s) and Detect Non-Doc Changes (9s) each pay
   checkout + `setup-beam`. One "static gates" job removes three setup cycles.
6. **Path-gate or retire low-value heavy lanes.** Installer Host Smoke (5.9m),
   Mix Task Tests (5.3m) and Docs Warnings (5.1m) are candidates for
   changed-surface selection. Measure before removing; fold into
   `2026-11-02-ci-path-aware-test-lanes.md`, which already owns the classifier.
7. **Admin suite runs twice** in Support Contract Admin (186s). Settle together
   with the allow-list coverage question in
   `2026-09-18-support-contract-admin-runs-suite-twice.md`.

## Lessons from the v2.12 red runs (2026-12-20)

- **Exact dependency-version assertions are a maintenance trap.** Five browser
  evidence sites hardcoded `phoenix_live_view "1.2.16"`; the 1.2.18 patch failed
  every browser lane. Assert semver shape and cross-consistency (demo == admin),
  or derive the expected value from the lock.
- **Intentional compilation in tests needs `Code.with_diagnostics`.** The guide
  test compiles a deliberately broken recipe as a negative control; under
  `--warnings-as-errors` its diagnostics aborted an otherwise green suite.
- **A shared sandbox owner is fragile when async DB work can be killed.** A
  LiveView task killed mid-query disconnects the shared connection, the
  ownership manager unshares, and the pool stays in `:manual` for the rest of
  the run. Long-lived browser test servers should use a regular connection pool
  and reset per scenario instead of sandbox ownership.
- **Dialyzer wants exact types for constant-returning APIs.** `map()`, `atom()`
  and `[atom()]` are supertypes of the success typing; closed unions,
  `nonempty_list/1`, literal tables and precise result maps remove the warnings
  without adding ignore-ledger entries (the ledger is at 13/15).

## Acceptance

- A red preflight failure ends the run in about 3 minutes and skips the heavy
  lanes; a green run keeps every current assertion and adds no runner-minutes.
- Browser lanes run whenever UI/admin/Storybook/demo inputs change, independent
  of Hex Audit.
- Hex Audit still blocks on a lock-changing PR and still runs on a schedule.
- Cache keys invalidate only the package whose lock changed.
- Required `CI Green` and `Guard Release Trigger` semantics are unchanged.
- No new dependency is added.
