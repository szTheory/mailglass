---
phase: 189-admin-absence-surface
reviewed: 2026-12-11T00:00:00Z
depth: standard
files_reviewed: 12
files_reviewed_list:
  - lib/mailglass/operator/delivery_absence.ex
  - lib/mailglass/operator/deliveries.ex
  - mailglass_admin/lib/mailglass_admin/operator/health_overview.ex
  - mailglass_admin/lib/mailglass_admin/operator_live.ex
  - mailglass_admin/test/support/operator_fixtures.ex
  - mailglass_admin/test/support/endpoint_case.ex
  - mailglass_admin/test/support/absence_live.ex
  - docs/api_stability.md
  - docs/brand-v2-compatibility.md
  - mailglass_admin/docs/design-system.md
  - reference/persona_spec/absence_scenarios.ex
  - reference/demo_app/storybook/areas/delivery_absence.story.exs
findings:
  critical: 0
  warning: 2
  info: 3
  total: 5
  necessity: 0
status: issues_found
---

# Phase 189: Code Review Report

**Reviewed:** 2026-12-11
**Depth:** standard
**Status:** issues_found

## Summary

The core safety properties hold. The all-clear needs `:confirmed_flowing` and a queued count of exactly 0, so nil, loading and unknown values all withhold it. Reads are tenant-bound, and stale async results are discarded by tenant tag. The 8s guard rescues and kills the read, mapping any failure to `:unavailable`. `telemetry: true` is not passed. The `absence` URL param goes through a closed enum, so there is no `String.to_atom` on user input. The test reader seam lives only in `test/support` and is injected through assigns (`assign_new`), so it cannot change prod behaviour. No planning ids leaked into shipped docs. I found two real defects, both in drill-in and refresh behaviour.

## Warnings

### WR-01: Awaiting-report list can disagree with the verdict's count (deferral clause missing from `restrict/3`)

**File:** `lib/mailglass/operator/delivery_absence.ex:264-272`, `lib/mailglass/operator/deliveries.ex:256-262`
**Issue:** The verdict counts unconfirmed rows with `deferred_after_hours: 72` (`Verdict` count_filters, `delivery_absence.ex:246`). `restrict(:awaiting_report, tenant_id: ...)` builds a window with `deferred_after_hours: nil`, so `deferral_clause/2` is skipped. Rows whose last event is `:deferred` and that were dispatched less than 72h ago are excluded from the verdict's evidence but included in the drill-in list. The card then links to a list that can be larger than the number the verdict judged. This breaks the D-05 intent that list and verdict "can never disagree". The parity test passes only because `read_tenant/1` also omits the deferral clause, so it does not cover the verdict's own count.
**Fix:** Have the drill-in pass the same threshold, for example `restrict(query, :awaiting_report, tenant_id: tenant_id, deferred_after_hours: DeliveryAbsence.verdict_defaults().deferred_after_hours)`. Add a parity test against `evidence.unconfirmed` that includes a recent `:deferred` row.

### WR-02: Delivery updates restart in-flight absence reads, so a busy account can stay on "Checking" and the reads can pile up

**File:** `mailglass_admin/lib/mailglass_admin/operator_live.ex:621-633, 644-649`
**Issue:** `refresh_visible_state/1` calls `start_absence_read(force?: false)`. `absence_fresh?/2` requires `is_map(absence)`, so while the state is `:loading` every `{:delivery_updated, ...}` message passes the check and restarts both legs. It also resets `absence_queued` to nil. For a tenant that receives events more often than the read takes, the card never settles. Each restart discards a read that was nearly finished and starts another DB-heavy one (the verdict runs several queries). The 30s reuse window only helps after a result lands. Coalescing is therefore incomplete: it coalesces settled results but not in-flight ones.
**Fix:** When `absence == :loading` and `absence_for == tenant_id`, keep the running legs and do not restart.

```elixir
defp start_absence_read(socket, false) when ... ,
  do: if(absence_in_flight?(socket, tenant_id) or absence_fresh?(socket, tenant_id), do: socket, else: restart)
```

## Info

### IN-01: `restrict/3` does not scope by tenant on its own

**File:** `lib/mailglass/operator/delivery_absence.ex:264-276`
**Issue:** Unlike every other builder in the module (`dispatched_query`, `stuck_queued_query`), `restrict/3` adds no `tenant_id` where clause and no `Tenancy.scope`. It only validates that `tenant_id` is present, and `Deliveries.scoped_query/2` adds the clause. It is `@doc false`, but a future caller could take the "tenant_id is required" check as proof of scoping.
**Fix:** Apply `where tenant_id` and `Tenancy.scope` inside `restrict/3`, or note in the doc that the caller must scope.

### IN-02: Queued count is not re-read while a settled verdict is reused

**File:** `mailglass_admin/lib/mailglass_admin/operator_live.ex:624, 644-649`
**Issue:** The 30s reuse is keyed on `absence` only. After a delivery update, the card can render the all-clear with an `absence_queued` count up to 30s old, while the Health headline reads "No issues found". This is bounded and fails toward the old data, so it is not a correctness bug. It does mean the "queued exactly 0" gate is only as fresh as the reuse window.
**Fix:** Re-read the cheap queued leg on every refresh and reuse only the verdict, or document the 30s bound in the design-system note.

### IN-03: Duplicated `case`-per-reason copy construction and an unused `_reason` fallback

**File:** `mailglass_admin/lib/mailglass_admin/operator/health_overview.ex:266-318`
**Issue:** Each `absence_copy/4` clause repeats the `defaults_for/1` plus `case reason` shape, with a `_other` branch that hides unexpected reasons behind generic text. The contract test covers the closed reason set, so the fallbacks are dead in normal operation. This is not a bug, only extra surface to maintain.
**Fix:** None needed now. If the copy table grows, move it to a keyed data table.

---

_Reviewed: 2026-12-11_
_Reviewer: Claude (gsd-code-reviewer)_
_Depth: standard_

## Fix status

**Fixed:** 2026-12-11

- **WR-02: fixed.** `start_absence_read/2` now keeps a read that is already in flight for the same Account (`absence_in_flight?/2`). A refresh no longer restarts the legs or clears the queued count. Only an Account change, a forced Refresh, or a settled result older than 30s starts a new read. Tests in `mailglass_admin/test/mailglass_admin/operator/absence_live_test.exs`: five rapid delivery updates start one read per leg and the card stays on "Checking" until it settles to the earned state; an Account change discards the old read. Mutation-proven: reverting the guard fails the first test.
- **WR-01: documented, behaviour unchanged.** The drill-in list intentionally follows `read_tenant/1` (CONTEXT D-05). A comment above `restrict/3` and a sentence in `mailglass_admin/docs/design-system.md` now say the list can include recently deferred rows the verdict excludes, so the card prints no count.
- **IN-01, IN-02, IN-03: accepted, deferred.** No change in this fix.
