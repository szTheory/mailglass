# Phase 190: Sender-Domain Preflight (gated, cuttable) - Context

**Gathered:** 2026-12-11 (autonomous; research-based decisions per CLAUDE.md Decision Policy)
**Status:** Ready for planning (one docs-only plan)
**Mode:** auto. No owner available. The go/no-go is decided by documented evidence and is reversible, so it is not escalated.

<domain>
## Phase Boundary

PREF-01 is a recorded go/no-go on whether a sending-only Resend key can call the domains endpoint and whether a sender-domain preflight is worth shipping. PREF-02 and PREF-03 exist only on go. Result: **NO-GO**. This phase ships no library code, no Mix task, no config key, no guide.
</domain>

<decisions>
## Implementation Decisions

Evidence and URLs are in `190-RESEARCH.md`.

- **D-01 (decision record, PREF-01): NO-GO, preflight cut.** A Resend `sending_access` key "Can only send emails" (https://resend.com/docs/api-reference/api-keys/create-api-key). Resend's error reference lists `restricted_api_key` as HTTP 401 "This API key is restricted to only send emails." with the action "Use a key with 'Full access' to perform actions other than sending emails." (https://resend.com/docs/api-reference/errors, fetched 2026-12-11). So `GET /domains` and `GET /domains/{id}` need a `full_access` key. The cohort that matters, adopters running the recommended sending-only key, would get an unverifiable answer every time, and the others already see the same fact in the dashboard and at first send (403 `validation_error` "The `domain.com` domain is not verified"). The credential needed (full access) is the one Resend says not to ship in an app. Cost: a provider-specific module, an enum that drifts, a March 9, 2027 default-limit change, and a privileged secret on operator machines, for a tool that mostly says "can't tell".
  **Rule that flips it:** re-open if (a) Resend documents a read-only or domains-read scope usable by restricted keys, or (b) a real adopter asks and agrees to supply a full-access key, ideally after the live `curl` in D-02. Then start from "Preserved contract" below.
- **D-02 (live verification is optional and owner-only):** No credentials exist in this environment, so the 401 was not observed live. The decision does not need it, because the exclusion rests on affirmative documentation, not on missing documentation. Milestone-close runbook item, optional, non-gating, credentials class: with a real sending-only key in the shell, `curl -sS -w '\n%{http_code}\n' 'https://api.resend.com/domains?limit=1' -H "Authorization: Bearer $RESEND_SENDING_KEY"` is expected to print HTTP 401 with `restricted_api_key`. If it returns 200 instead, D-01's flip rule (a) is met: open a follow-up to re-scope. Do not ask now.
- **D-03 (rejected: GO with fail-open `:unverifiable`):** Considered because it would not depend on the answer. Rejected: the answer is not ambiguous, and a tool that returns `:unverifiable` for the primary cohort by construction reports no information, adds a provider-specific surface to a provider-agnostic `deliverability/`, and invites adopters to mint a full-access key to make it work. Fail-open semantics are kept only as the preserved contract.
- **D-04 (deviation from SEED-008 recorded):** SEED-008 asked for boot-time refusal ("check the configured From domain against the provider's verified-domains endpoint and refuse to start if absent", with `bootstrap!/0` named as the natural site). That is not adopted, for two independent reasons. The research constraint: `bootstrap!/0` runs at `Application.start` and lazily from `Runtime.current/0`, is a synchronous validate-then-store step, and a network call there makes a provider outage or restricted key a crash loop (PITFALLS 15). The evidence constraint: even outside boot the check needs a credential the app does not hold. SEED-008 itself lists failing open as a design caution. The deviation is therefore fully reasoned here and needs no owner confirmation; ROADMAP's "owner should confirm" is satisfied by this record and can be revisited via the flip rule.
- **D-05 (cut mechanics):** per the roadmap cut rule, PREF-02 and PREF-03 move to Future Requirements in `REQUIREMENTS.md` (one line each, noting "gated on D-01 flip rule"); traceability rows change to moved-to-future; PREF-01 is marked complete; the coverage counts are corrected by hand and footnoted so no row is left Pending. ROADMAP Phase 190 is marked complete as "NO-GO, cut" with success criteria 2 and 3 annotated not applicable. The existing Future Requirements line "Preflight for Mailgun, SendGrid, Postmark (account token) and SES" stays.
- **D-06 (Phase 191 hand-off):** TRUTH-03 corrects SEED-008 in two places, not one: the stale "Swoosh's client can make the preflight GET" claim (`Swoosh.ApiClient` has only `post/4` taking a `Swoosh.Email.t()`, and the Resend adapter builds only send and batch URLs), and the preflight item, which now points at this decision and the flip rule. `guides/jobs.md` and `JTBD-COVERAGE.md` name the preflight as deferred, with the reason in one sentence. Phase 191 proceeds unchanged.
- **D-07 (what to tell adopters instead, docs only, in 191):** verify the domain in the Resend dashboard; run `mix mail.doctor --domain <d>` for SPF/DKIM/DMARC from DNS (zero HTTP, no credential); rely on the shipped absence signal (`mix mailglass.absence`, admin health card, telemetry) for "mail is accepted but not arriving". No new copy invented here; the 191 plan owns wording within brand voice.
- **D-08 (invariants that stay true, no new test lane):** `Runtime.bootstrap!/0` makes no provider call, `mix mail.doctor` makes zero HTTP calls, no API key is read for domain checks. They hold today because nothing was added. Do not add a new CI lane or ExUnit exclusion tag to pin them; if the plan wants a guard, one source-scan assertion in an existing contract test is the ceiling.

### Plan sketch (one plan, docs-only, no tracer needed)

- **190-01 (single plan, one wave):** write the decision into REQUIREMENTS.md (PREF-01 complete, PREF-02/03 to Future Requirements, traceability and coverage footnote), ROADMAP.md (Phase 190 complete as NO-GO, progress row, SC annotations), and confirm `mix mailglass.docs.check` plus the existing docs/contract tests still pass. Commit as `docs(190): ...`. No `feat:` commit, so no release-trigger classification risk. No SUMMARY claim of code delivered.

### Claude's Discretion
Exact wording of the REQUIREMENTS and ROADMAP annotations; whether to add the single source-scan guard in D-08.
</decisions>

<canonical_refs>
## Canonical References
- `.planning/phases/190-sender-domain-preflight-gated-cuttable/190-RESEARCH.md` (evidence, URLs, preserved contract)
- `.planning/ROADMAP.md` Phase 190 (cut rule) and Phase 191; `.planning/REQUIREMENTS.md` PREF-01..03 and Future Requirements
- `.planning/seeds/SEED-008-delivery-absence-detection.md` (original boot-time ask, stale Swoosh claim)
- `.planning/research/v2.12-delivery-absence/PITFALLS.md` (pitfalls 15-16), `STACK.md` (provider table), `SUMMARY.md`
- `.planning/phases/188-telemetry-mix-task-and-alerting-recipe/188-CONTEXT.md` (exit-code convention 0/1/2, `mailglass.absence` task as precedent)
- `deps/swoosh/lib/swoosh/api_client.ex`, `deps/swoosh/lib/swoosh/adapters/resend.ex`, `lib/mailglass/webhook/providers/ses.ex:599-607` (`:httpc` seam precedent)
- https://resend.com/docs/api-reference/errors, https://resend.com/docs/api-reference/api-keys/create-api-key, https://resend.com/docs/api-reference/rate-limit, https://resend.com/docs/api-reference/domains/list-domains
</canonical_refs>

<specifics>
## Preserved contract (only if D-01 flips)

- `mix mailglass.preflight --domain <d> --provider resend [--strict] [--format text|json]`; domain from `--domain` only; separate full-access key from config `{M, F, A}` or env name, never the sending key.
- Verdicts closed: `:verified | :not_verified | :unverifiable` (ROADMAP says `:inconclusive`; reconcile with the 188 word `unverifiable` and pin with a drift test). Exit 0 / 1 / 2 as in Phase 188 (`DeliveryAbsence.exit_code/1` pattern: one public mapping function, exhaustively tested against the verdict list).
- Only a definitive not-verified `status` on a matched domain is exit 1. 401 (`restricted_api_key`, `missing_api_key`, invalid key), 403, 429 (report `retry-after`, never sleep), 5xx, timeout, cross-host redirect, malformed body, domain absent from a truncated list: exit 2 with a reason atom.
- `:httpc` through an injectable module (`Mailglass.Config`-supplied, no `compile_env`), 3-5 s timeouts, `autoredirect: false`, `verify_peer` with hostname check, `limit=100` with a page cap, no new dependency, no optional-dep gate needed.
- Never in `bootstrap!/0`; never blocks boot; no telemetry or log carries the key, headers, or recipient data; errors are structs.
- Tests: fake HTTP module, no network in CI; mutation-proven contract tests for fail-open and key redaction (template `mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs`); `bootstrap!/0` and `mail.doctor` source scans.
- Docs: guide plus an api_stability section for the CLI/JSON contract.
- Plan shape then: 2-3 plans, tracer first (verdict mapping against a fake HTTP seam), then CLI and redaction contract test, then docs.
</specifics>

<deferred>
## Deferred Ideas
- Resend preflight itself (PREF-02/03), reopened only via the D-01 flip rule.
- Mailgun, SendGrid, Postmark (account token), SES preflight (already in Future Requirements; none re-verified here).
- `mix mail.doctor --delivery`; any provider-API call from `mail.doctor`.
- Optional live `curl` confirmation (D-02), owner-only, non-gating.
</deferred>
