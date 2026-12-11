---
phase: 186-read-model-core-and-truth-fixes
verified: 2026-12-10T23:50:00Z
status: passed
score: 7/7 requirements verified
behavior_unverified: 0
---

# Phase 186 Verification

**Goal:** per-tenant dispatched-unconfirmed and stuck-queued read model at measured, bounded cost; repo stops claiming mechanisms it lacks.

## Machine evidence run by the verifier

- `mix compile --warnings-as-errors`: exit 0
- `mix format --check-formatted`: exit 0
- Specified `mix test ... --seed 0`: 226 tests, 0 failures, 1 skipped (pre-existing skip; scoped run)

## Per-requirement evidence

| Req | Status | Evidence |
|---|---|---|
| ABSM-01 | VERIFIED | `lib/mailglass/operator/deliveries.ex:144` projects `dispatched_at`; covered by operator tests in the run |
| ABSM-02 | VERIFIED | `Mailglass.Operator.DeliveryAbsence` `candidate_query/1`: tenant-scoped, status `:sent`/`:dispatched`, `delivered_at` nil, `terminal == false`, excludes bounced/rejected/complained/unsubscribed/failed/opened/clicked, lookback clamped to 168h, N configurable. Oracle matrix in `delivery_absence_test.exs` |
| ABSM-03 | VERIFIED | Separate `stuck_queued` finding (own query, own 720h lookback), never summed with dispatched_unconfirmed |
| ABSM-04 | VERIFIED | `delivery_absence_contract_test.exs` has two-tenant isolation, GetFluent-shape stall, tenant_id guard (ArgumentError) and read-only structure tests; `Tenancy.scope/2` applied; only `Repo.one` and `Repo.all` are used; `schema_isolation_integration_test.exs` passes |
| ABSM-05 | VERIFIED | `.planning/research/v2.12-delivery-absence/EXPLAIN-186.md` records 1,000,040 tenant rows with EXPLAIN ANALYZE: worst candidate p50 117.11 ms, removal ratio 0.23, decision V07 skip. A mechanical rule is unit-tested and `explain_186_artifact_contract_test.exs` pins the artifact. The measurement is local Postgres 14 and self-attested (CI uses 16, so indicative); the task itself is not re-run here |
| TRUTH-01 | VERIFIED | `Mailglass.Outbound` moduledoc (outbound.ex ~L50) now says the reconciler handles orphan webhook events and that stuck `:queued` rows are detected by `DeliveryAbsence.read_tenant/1`; `outbound_moduledoc_contract_test.exs` resolves named modules and functions and has claim-checker teeth tests |
| TRUTH-02 | VERIFIED | `components/mail_client_defenses_test.exs` asserts text-decoration, fluid 600px max-width container and mso-line-height-rule on rendered HTML, with mutation tests that must change the HTML and flip the detector |

## ROADMAP success criteria

1-5 are all met by the above. SC1 (a row shows `dispatched_at` and no `delivered_at`) is exercised by the projection plus the read-model tests.

## Anti-patterns / gaps

None blocking. Notes (non-blocking):
- The ROADMAP and REQUIREMENTS checkboxes for phase 186 are still unticked ("Pending"), which is a bookkeeping task for the orchestrator.
- The EXPLAIN evidence is local, not CI-attested.
- `.planning/state.json` is modified in the working tree (pre-existing, not part of this phase).

## Human verification

None required (D-52). All items are machine-verified.
