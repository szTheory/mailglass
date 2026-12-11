# Phase 190: Sender-Domain Preflight (gated, cuttable) - Research

**Researched:** 2026-12-11
**Domain:** Resend API key scopes, `GET /domains`, provider preflight feasibility
**Confidence:** HIGH on the go/no-go (affirmative official statements, not absence); MEDIUM on the domain status enum (spread across several pages)

<user_constraints>
## User Constraints (from CONTEXT.md)

Written alongside this file: see `190-CONTEXT.md`. Standing constraints inherited from `CLAUDE.md` and `.planning/AUTONOMOUS-PLAYBOOK.md`:

- Decision Policy: research first, decide, escalate only genuine strategic forks. No owner is available (`/gsd-autonomous --auto`).
- Verification Policy D-52: zero owner UAT. Owner hand-off is limited to ship/no-ship, brand, secrets/credentials/interactive login, physical devices.
- Things not to do: no `Application.compile_env*` outside `Mailglass.Config`; no direct `Swoosh.Mailer.deliver/1`; no PII in telemetry; match error structs, never message strings; open/click tracking untouched.
- Roadmap cut rule (Phase 190): if PREF-01 records no-go, PREF-02 and PREF-03 move to Future Requirements, the phase closes with the decision record only, and Phase 191 proceeds unchanged.
- Deferred ideas: Mailgun, SendGrid, Postmark, SES preflight (already in Future Requirements); hour-of-week baselines; `mix mail.doctor --delivery`.
</user_constraints>

<phase_requirements>
## Phase Requirements

| ID | Description | Research Support |
|----|-------------|------------------|
| PREF-01 | Recorded go/no-go on whether a sending-only Resend key can call the domains endpoint and whether the preflight is worth shipping | Sections "Core finding" and "Worth shipping" below. Result: NO-GO. |
| PREF-02 | If go, `mix mailglass.preflight` with exit 0/1/2, fail-open | Cut. The contract is retained under "If the decision flips" so a future phase starts from it. |
| PREF-03 | Never in `bootstrap!/0`, key redacted, `mail.doctor` zero-HTTP | Cut as a feature. The invariants already hold today and are asserted for free (see Validation). |
</phase_requirements>

## Summary

**Decision: NO-GO. The preflight is cut.** A Resend sending-only key (`sending_access`) cannot call `GET /domains` or `GET /domains/{id}`. Resend's own error reference documents `restricted_api_key` as HTTP 401, "This API key is restricted to only send emails.", with the action "Use a key with 'Full access' to perform actions other than sending emails." The API-key reference defines `sending_access` as "Can only send emails." The list-domains page itself says nothing about permissions, so the exclusion rests on those two affirmative statements, not on silence.

The consequence is structural, not a doc gap. The adopter in the incident (SEED-008) and the recommended Resend setup both ship a sending-only key in the app. A preflight would therefore need a second, `full_access` credential that the app does not hold and that Resend tells adopters not to ship. For the common cohort the tool would answer `:unverifiable` every time. For the minority who hand it a full-access key, the same fact is already visible in the Resend dashboard and surfaces at first send as a 403 `validation_error` "The `domain.com` domain is not verified" (documented in the same error reference). The phase therefore closes with the decision record only, PREF-02/03 move to Future Requirements, and Phase 191 proceeds unchanged.

**Primary recommendation:** Record NO-GO in `190-CONTEXT.md` (D-01), move PREF-02/03 to Future Requirements, point SEED-008's preflight item at the decision at Phase 191 close-out, and ship nothing else. Do not build the fail-open "GO" variant: its primary-cohort answer is always `:unverifiable`, which is a tool that mostly says "can't tell".

## Architectural Responsibility Map

| Capability | Primary Tier | Secondary Tier | Rationale |
|------------|-------------|----------------|-----------|
| Provider domain-verification read (cut) | Provider API (Resend) | Mix task (operator-run) | Only the provider knows verification state; mailglass `mail.doctor` is DNS-only and zero-HTTP by contract. |
| Send-time domain rejection (existing) | Provider API | `Mailglass.Outbound` failure record | Resend returns 403 `validation_error` for an unverified `from` domain; the existing outbound path records the failure. |
| Absence of delivery confirmation (shipped 186-189) | Database | Admin, Mix task, telemetry | Already owns the "mail is not arriving" signal regardless of cause. |

## Core finding: key scope for `GET /domains`

| Fact | Evidence | Tag |
|------|----------|-----|
| `sending_access` "Can only send emails" (plus three Inbox calls); `full_access` "Can create, delete, get, and update any resource." | https://resend.com/docs/api-reference/api-keys/create-api-key (fetched 2026-12-11) | [CITED] |
| `restricted_api_key`, HTTP 401: "This API key is restricted to only send emails." Action: "Use a key with 'Full access' to perform actions other than sending emails." | https://resend.com/docs/api-reference/errors (fetched 2026-12-11) | [CITED] |
| Sending access "allows the API key to only send emails"; can be limited to one domain. Changelog post 2023-04-12, updated 2026-07-09. | https://resend.com/changelog/new-api-key-permissions | [CITED] |
| `GET https://api.resend.com/domains` page states no permission requirement. Not a contradiction: the error reference governs all non-sending endpoints. | https://resend.com/docs/api-reference/domains/list-domains | [CITED] |
| 403 `restricted_api_key` is a different case: "API key is not active". 401 `validation_error` "API key is invalid" (sending endpoints) vs 400 (other endpoints) for a deleted key. 401 `missing_api_key`. | errors page | [CITED] |
| A web search summary corroborates 401 `restricted_api_key` on `GET /domains` for sending keys, but its only concrete example was third-party. | WebSearch 2026-12-11 | [ASSUMED] (corroboration only) |

**Residual risk:** I did not call the endpoint with a live sending-only key (no credentials in this environment). The conclusion does not need it: the documented rule is affirmative ("only send emails"). If the owner ever wants live proof, it is one `curl` with a real key: `curl -sS -o /dev/null -w '%{http_code}\n' https://api.resend.com/domains?limit=1 -H "Authorization: Bearer $RESEND_SENDING_KEY"` expecting `401`. That is a credentials item, optional, and does not gate this decision (see CONTEXT D-02).

## Resend domains API facts (kept for the future phase)

| Item | Value | Source |
|------|-------|--------|
| List | `GET https://api.resend.com/domains`, `Authorization: Bearer re_...` | list-domains page |
| Query | `limit` (1-100, listed as required), `after`, `before` (cursor by domain id; not both) | list-domains page |
| Pagination | Response has `object: "list"`, `has_more`, `data[]`. "Starting March 9, 2027, this endpoint will return 100 domains by default." | list-domains page |
| List item fields | `id`, `name`, `status`, `created_at`, `region`, `open_tracking`, `click_tracking`, `capabilities.{sending,receiving}` (`enabled`/`disabled`) | list-domains page |
| Retrieve | `GET https://api.resend.com/domains/{domain_id}`; adds `records[]` (`record` = SPF/DKIM/Tracking, `name`, `type`, `ttl`, `value`, `status`, `priority`) and `tracking_subdomain` | get-domain page |
| No lookup by name | Only list-then-filter, or retrieve by id | both pages |
| Status enum | Top-level `status`: `verified`, `partially_verified`, `partially_failed`, `failed`, `pending`, `not_started`; `temporary_failure` appears in dashboard docs for a previously verified domain whose record is no longer detected. The API pages link to a status list but do not inline it. | domain-updated webhook docs and manage-domains guide, via search 2026-12-11 (https://resend.com/docs/webhooks/domains/updated, https://resend.com/docs/dashboard/domains/manage-domains) [CITED, enum assembled from two pages: MEDIUM] |
| Rate limit | Default "10 requests per second per team", across all keys. Headers on every response: `ratelimit-limit`, `ratelimit-remaining`, `ratelimit-reset` (seconds), `retry-after` (seconds). Over the limit: HTTP 429, error `rate_limit_exceeded`. | https://resend.com/docs/api-reference/rate-limit (2026-12-11) [CITED] |
| Region | Example `us-east-1`; other values not listed | get-domain page |

## Swoosh cannot make this GET (SEED-008 is right on this one)

`[VERIFIED: deps/swoosh/lib/swoosh/api_client.ex:15-25]` The `Swoosh.ApiClient` behaviour defines one request callback, quoted verbatim:

```elixir
@callback post(url, headers, body, Swoosh.Email.t()) ::
            {:ok, status, headers, body} | {:error, term()}
```

It takes a `Swoosh.Email.t()` and only POSTs. `[VERIFIED: deps/swoosh/lib/swoosh/adapters/resend.ex:102-115]` the Resend adapter declares `use Swoosh.Adapter, required_config: [:api_key]` and builds only the send and batch URLs (`url = [base_url(config), @api_endpoint]`). It has no domains function. Route if ever built: `:httpc` through the existing seam, as `lib/mailglass/webhook/providers/ses.ex:599-607` does (`httpc_client(config)` reading a config-supplied module, else `Mailglass.Config.ses_http_client()`). This confirms the Phase 191 correction (TRUTH-03): the seed's claim that Swoosh's client can make the preflight GET is wrong.

## Worth shipping? No

1. **Credential mismatch.** The check needs a `full_access` key. Resend's own guidance (per the search result, restating the dashboard doc) is to keep one full-access key for admin work and never ship it in an app. mailglass would be asking adopters to expose their most privileged key to a Mix task on a laptop or CI.
2. **Primary cohort gets nothing.** Adopters on the recommended sending-only key get `:unverifiable` 100% of the time.
3. **Redundant signal.** A `from` on an unverified domain is rejected by Resend at send with 403 `validation_error` ("The `domain.com` domain is not verified. Please, add and verify your domain."); mailglass already records the failed delivery, and shipped Phases 186-189 flag the case where mail is accepted but never confirmed. `mix mail.doctor` covers SPF/DKIM/DMARC from DNS with no credential.
4. **Provider-specific surface in a provider-agnostic core.** `deliverability/` names no provider today. A Resend-only module, status enum drift (`temporary_failure`, `partially_*` spread over pages), the March 2027 default-limit change, and region quirks are ongoing maintenance for a path that mostly reports "can't tell".
5. **Reversible.** Nothing is lost by cutting: the contract is preserved below and Future Requirements already lists other providers.

## If the decision flips (kept so a future phase starts warm)

Flip rule: re-open when (a) Resend documents a read-only or domains-read scope usable by restricted keys (watch https://resend.com/changelog), or (b) a real adopter asks and agrees to supply a full-access key, ideally after a live `curl` proves behaviour. Then reuse this design, which also records the SEED-008 deviation:

- **Deviation from SEED-008's boot-time refusal:** explicit `mix mailglass.preflight`, fail-open, never in `Runtime.bootstrap!/0` (it runs from `Application.start` and lazily from `Runtime.current/0`, so a network call there is a startup dependency in a synchronous validate-then-`persistent_term` step), never blocks boot. SEED-008 itself lists "consider failing open with a loud log rather than refusing to boot" as a design caution.
- **CLI:** `mix mailglass.preflight --domain <d> --provider resend [--strict] [--format text|json]`. Verdicts closed: `:verified | :not_verified | :unverifiable`. Exit codes aligned with Phase 188: 0 verified, 1 not verified, 2 unverifiable. `--strict` only changes whether `:unverifiable` is exit 2 versus 0; it never turns an auth failure into `:not_verified`. Note: ROADMAP SC2 names the third verdict `:inconclusive`; the 188 convention says `unverifiable`. Pick one in that phase and make a drift test pin it.
- **Mapping:** 401 `restricted_api_key` / `missing_api_key` / `validation_error` invalid key, 403, 429, 5xx, timeout, redirect to another host, malformed body, domain not in list (when the list is truncated) -> `:unverifiable` with a reason atom. Only a definitive `status` in the not-verified set on a matched domain -> `:not_verified`. `verified` with `capabilities.sending == "enabled"` -> `:verified`.
- **Transport:** `:httpc` via an injectable module (config-supplied, `Application.get_env` through `Mailglass.Config`, never `compile_env`), `connect_timeout` and `timeout` of 3-5 s, `autoredirect: false`, `ssl: [verify: :verify_peer, cacerts: :public_key.cacerts_get(), ...]` with hostname check, one request, `limit=100`, page on `has_more` with a hard cap. Honor `retry-after` only by reporting it, never by sleeping.
- **Credential:** separate key config (`{M, F, A}` or env name), never the sending key, never printed, never in telemetry, errors carry no request headers. Domain from `--domain` only (no sniffing of configured from-address; config has no from key).
- **Tests:** fake HTTP module, no network in CI; contract test for fail-open (every failure shape maps to unverifiable, never to not-verified) and key redaction (sentinel key absent from stdout, stderr, logs, exception messages), mutation-proven as in `phase175_prohibition_contract_test.exs`; a `bootstrap!/0` source scan proving no preflight call; `mail.doctor` zero-HTTP scan. Optional-dep gating: none needed (`:httpc`, `:inets`, `:ssl` are OTP), so `mix compile --no-optional-deps --warnings-as-errors` is unaffected.
- **Other providers (note only):** Mailgun `GET /v4/domains/{name}` (Basic auth, region base URL); Postmark `GET /domains` needs an account token `X-Postmark-Account-Token`, not the server token; SendGrid `GET /v3/whitelabel/domains` needs a Sender Authentication read scope (unverified this pass); SES `GetEmailIdentity` needs SigV4. All from the v2.12 STACK research; none re-verified here.

## Don't Hand-Roll / Pitfalls (for the cut path)

- Do not add a "GO with always-unverifiable" check to look like progress; it produces a green-looking tool with no information.
- Do not edit `release-target.json` or `STATE.md` by hand. Doc and requirement edits are ordinary commits.
- Pitfall: Phase 191's TRUTH-03 must correct SEED-008's Swoosh claim and point the preflight claim at this decision; do not drop the seed item silently.
- Pitfall: `REQUIREMENTS.md` traceability rows for PREF-02/03 must change from "Pending (gated)" to moved-to-future, and the coverage counts (22 total) must stay honest (adjust or footnote, do not leave 3 pending).

## Validation Architecture

| Property | Value |
|----------|-------|
| Framework | ExUnit (existing) |
| Quick run | `mix mailglass.docs.check` and `mix test test/mailglass/docs_contract_test.exs` (or the repo's existing docs contract test) |
| Full suite | `mix test` per root gate |

Because the phase ships no code, verification is documentary and cheap:

- Grep guard: `Runtime.bootstrap!/0` and `lib/mailglass/deliverability/` contain no HTTP client call (already true; asserted by reading, optionally pinned by an existing-style source-scan test if the plan wants a regression guard; low value, do not add a new lane).
- REQUIREMENTS.md: PREF-02/03 listed under Future Requirements; traceability rows updated; PREF-01 marked complete.
- ROADMAP.md: Phase 190 marked complete with "NO-GO, cut" and plan count; SC2/SC3 annotated as not applicable.

## Security Domain

| ASVS | Applies | Control |
|------|---------|---------|
| V2/V3/V4 | no | no new code |
| V6 Cryptography / secrets | future only | key never logged; TLS verify_peer |
| V5 Input validation | future only | `--domain` validated as hostname |

Cutting the feature removes the threat surface (a full-access credential on operator machines) entirely.

## Assumptions Log

| # | Claim | Section | Risk if Wrong |
|---|-------|---------|---------------|
| A1 | A live sending-only key returns 401 `restricted_api_key` on `GET /domains` (documented rule, not live-tested) | Core finding | Low: if Resend allowed it, flip rule (b) applies and the retained design is ready. The cut is cheap to reverse. |
| A2 | Resend guidance says never ship the full-access key in an app (from a search summary of Resend's dashboard docs) | Worth shipping | Low: point 1 still holds from "sending_access only sends" alone. |
| A3 | Exact full status enum (`temporary_failure`, `partially_*`) | Domains API facts | None for the cut; matters only if the feature is revived. |

## Open Questions

1. **Live confirmation with a real key.** Unresolved only because no credentials exist here. Optional, owner-only, non-gating; listed as a milestone-close runbook item in CONTEXT D-02.

## Sources

### Primary (HIGH)
- https://resend.com/docs/api-reference/errors - `restricted_api_key` 401/403 entries (2026-12-11)
- https://resend.com/docs/api-reference/api-keys/create-api-key - `full_access` / `sending_access` definitions (2026-12-11)
- https://resend.com/docs/api-reference/rate-limit - 10 req/s per team, headers, 429 (2026-12-11)
- https://resend.com/docs/api-reference/domains/list-domains and https://resend.com/docs/api-reference/domains/get-domain - shapes, pagination (2026-12-11)
- https://resend.com/changelog/new-api-key-permissions - permission levels, updated 2026-07-09
- `deps/swoosh/lib/swoosh/api_client.ex`, `deps/swoosh/lib/swoosh/adapters/resend.ex`, `lib/mailglass/webhook/providers/ses.ex`, `lib/mix/tasks/mailglass.absence.ex` (read this session)

### Secondary (MEDIUM)
- https://resend.com/docs/webhooks/domains/updated and https://resend.com/docs/dashboard/manage-domains (status values, via search summary)
- `.planning/research/v2.12-delivery-absence/STACK.md` (other-provider table), `PITFALLS.md` pitfalls 15-16, `SUMMARY.md`, `.planning/seeds/SEED-008-delivery-absence-detection.md`

## Metadata

**Research date:** 2026-12-11. **Valid until:** 2027-03-09 (Resend's default-limit change lands; re-check scopes whenever the changelog mentions API keys).
