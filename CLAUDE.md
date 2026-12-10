# CLAUDE.md — mailglass

> Project guide for Claude Code (and any GSD-aware tool) working in this repo.
> This file is the front-page context. Detailed planning artifacts live in `.planning/`.

## What This Is

**mailglass** — a batteries-included transactional email framework for Phoenix. Composes on top of Swoosh (does not replace it), shipping the framework layer Swoosh deliberately omits: HEEx-native components, LiveView preview/admin dashboard, normalized webhook events (Anymail taxonomy), suppression lists, RFC 8058 List-Unsubscribe, multi-tenant routing, append-only event ledger, `mix mail.doctor` deliverability checks.

Three sibling Hex packages, MIT, no Node toolchain anywhere:
- **`mailglass`** — core lib (Phoenix + Ecto + Postgres required, Oban optional)
- **`mailglass_admin`** — mountable LiveView dashboard (dev preview shipped v0.1, prod admin shipped v0.5)
- **`mailglass_inbound`** — Action Mailbox equivalent (opened v1.1; now on its own stable contract (semver-honored since 1.0) — see `mailglass_inbound/docs/api_stability.md`)

**Marketing email and multi-channel notifications are permanently out of scope.** See `.planning/PROJECT.md` Out of Scope for the full list with reasoning.

**Current state (as of 2026-12-02):** v0.1 → v2.11 shipped. Latest published versions on Hex (read from the Hex API): `mailglass` 2.7.0 / `mailglass_admin` 2.7.0 / `mailglass_inbound` 2.4.0, published 2026-10-26 (core+admin linked; inbound on its own version line). No active milestone: v2.11 "Brand v2.0 Adoption" is on `main` and archived 2026-12-02, and none of it is published to Hex yet (publishing needs the release steps and the `hex-publish` approval). `.planning/STATE.md` is the live source of truth for milestone/phase status — read it rather than trusting any milestone number hardcoded in this file.

Release mechanics worth knowing before you touch them:

- Releases are authorized through a **fail-closed ledger**, `.planning/release-target.json` (`inactive` → `captured` → `authorized` → `published` → `completed` → `inactive`). Do not hand-edit it as part of other work; ledger edits are their own reviewed PR.
- A release is not finished when Hex accepts it. **Close-out** returns the ledger to `inactive` and advances the published baseline of record. Skipping it strands the ledger and fails `release-please` closed — the 2.5.0 strand ran about four weeks.
- The core package is rooted at `.` and claims every path not in `exclude-paths`, which is how tooling commits once became a phantom release (RELH-01; see Phase 93 and `.planning/todos/`). `Guard Release Trigger` now classifies shippability by commit KIND as well.
- Sibling pins are **no longer exact**. Since v1.15 Phase 125 the packages carry `~>` and the Release Please linked-versions plugin locks the minor at release time, so a core bump no longer drags a paired inbound release. Any doc describing a `{:mailglass, "== <core>"}` re-pin dance is stale.
- The old 1.5.1 recovery playbook (bot-merged release SHA gets no `ci.yml` run, so `gate-ci-green` blocks) is **obsolete** — `publish-hex.yml`'s `ensure-live-ci-runs` job handles it upstream.

Brand: Brand v2.0 is the current identity. Its pinned source is `brandbook/v2/brand.json`, with resolved values in `brandbook/tokens.json` and `brandbook/tokens.css`; compact tooling guidance lives in `DESIGN.md`. The old HTML book and sealed-flap references are historical v1 material.

## Where to Look

| If you need… | Read |
|---|---|
| The vision, scope, brand, locked decisions D-01..D-22 | `.planning/PROJECT.md` |
| Current-milestone REQ-IDs (v1.2: TEL/MIME/MGUN/AWS/TEST/GEN/ALIVE/OPS/DOCS/CLOSE). Shipped v1 REQ-IDs (84 across CORE/AUTHOR/PERSIST/…) are recorded under PROJECT.md "Validated Requirements" | `.planning/REQUIREMENTS.md` |
| The current-milestone roadmap (phase goals + success criteria + dependencies); per-milestone archives live in `.planning/milestones/` | `.planning/ROADMAP.md` |
| Adopter-facing user flows / jobs-to-be-done — the ramp-up map for anyone *using* the library | `guides/jobs.md` |
| Internal JTBD frontier map — what's built vs. gaps, priority ordering, the diminishing-returns line (feeds milestone planning) | `.planning/research/JTBD-COVERAGE.md` |
| Current state and next action | `.planning/STATE.md` |
| Verified 2026 versions, optional-dep gateway pattern, CI lane structure | `.planning/research/STACK.md` |
| Feature catalog with TS-/DF-/AF- IDs + competitor matrix | `.planning/research/FEATURES.md` |
| Module catalog, data flow diagrams, DDL, behaviour boundaries, 7-layer build order | `.planning/research/ARCHITECTURE.md` |
| 42 pitfalls with prevention strategies + phase mapping | `.planning/research/PITFALLS.md` |
| Single-page synthesis of all four research files | `.planning/research/SUMMARY.md` |
| Deep prior-art research (founding thesis, brand book, domain language, engineering DNA, ecosystem map, best-practices) | `prompts/` (12 files, source of truth for vocabulary + conventions) |
| Workflow toggles (granularity, parallelization, model profile, agents) | `.planning/config.json` |

## Engineering DNA — Conventions That Are Non-Negotiable

These are inherited from 4 prior shipped libraries (accrue, lattice_stripe, sigra, scrypath) and locked in `PROJECT.md`. Custom Credo checks (Phase 6) enforce them at lint time.

- **Pluggable behaviours over magic.** Narrow callbacks. Optional callbacks where lifecycle naturally supports skipping. `use Mailglass.Mailable` injects ≤20 lines.
- **Errors as a public API contract.** Structured `%Mailglass.Error{}` hierarchy with closed `:type` atom set documented in `api_stability.md`. Pattern-match by struct, never by message string.
- **Telemetry on `[:mailglass, :domain, :resource, :action, :start | :stop | :exception]`.** Metadata whitelisted to counts/statuses/IDs/latencies. **Never PII** (no `:to`, `:from`, `:body`, `:html_body`, `:subject`, `:headers`, `:recipient`, `:email`). Handlers that raise must not break business logic.
- **Append-only `mailglass_events` Postgres table.** UPDATE/DELETE raises SQLSTATE 45A01 via trigger. Idempotency keys via `UNIQUE` partial index — webhook replays are safe no-ops.
- **Multi-tenancy first-class from v0.1.** `tenant_id` on every record. `Mailglass.Tenancy.scope/2` behaviour. Cannot be retrofitted (D-09).
- **Sibling packages with linked-version releases.** Release Please with `separate-pull-requests: false` + linked-versions plugin. `mailglass_admin/mix.exs` declares `{:mailglass, "~> <core-major.minor>"}`, and the linked-versions plugin locks the minor at release time.
- **Fake adapter is the merge-blocking release gate.** `Mailglass.Adapters.Fake` is built FIRST per D-13. Real-provider sandbox tests are advisory only (daily cron + `workflow_dispatch`, never block PRs).
- **Custom Credo checks at lint time.** Twelve checks enforce domain rules. See `LINT-01..LINT-12` in REQUIREMENTS.md.
- **Optional deps gated through `Mailglass.OptionalDeps.*` modules.** `@compile {:no_warn_undefined, ...}` declared once + `available?/0` predicate + degraded fallback. CI lane `mix compile --no-optional-deps --warnings-as-errors` is mandatory.
- **Open/click tracking off by default.** Per-mailable opt-in. `NoTrackingOnAuthStream` Credo check raises at compile time on auth-context heuristics (`magic_link`, `password_reset`, `verify_email`, `confirm_account`).

## Brand & Voice (applies to docs, errors, log messages, UI)

mailglass is **clear, exact, confident (not cocky), warm (not cute), modern (not trendy), technical (not intimidating)** — "a thoughtful maintainer."

- Errors are specific and composed: "Delivery blocked: recipient is on the suppression list" — never "Oops!"
- Documentation prefers the direct word: "preview" not "experience the full rendering lifecycle."
- Visual palette: light Sand #F6F1E8, White #FFFFFF, Espresso #2A1D17, Deep Glass #0A6488, Sand Line #DDD3C4 and Muted Espresso #665850; dark Roast #1D1713, Roast Surface #2A211B, Bone #F3EEEA, Bright Glass #6CC6F0, Roast Line #43372E and Muted Bone #B9ADA3.
- Typography: Funnel Display SemiBold (600) for headings and page titles; Atkinson Hyperlegible Next (400/600) for body and interface text; Atkinson Hyperlegible Mono (400/600) for identifiers, addresses, headers and code.
- Write the product name as `mailglass` in prose, even at the start of a sentence; `Mailglass` is reserved for Elixir module names. The tagline is “See your email before it ships. Trace it after.”
- A delivery status is always written as a word. Its mark and color support the word; they never replace it.
- Mobile-first responsive admin UI. No glassmorphism, bevels, lens flares, or literal broken-glass visuals.

Source of truth: `brandbook/v2/brand.json`, `brandbook/tokens.json`, `brandbook/tokens.css` and `DESIGN.md`. `brandbook/brand-book.md` is retired v1 material.

## Domain Language (use these names, not synonyms)

Borrowed verbatim from battle-tested libraries (ActionMailer, ActionMailbox, Anymail, Laravel Mailable). Source: `prompts/mailer-domain-language-deep-research.md`.

These seven nouns remain the code and API vocabulary. Operator screens use the plain-language terms in `brandbook/v2/brand.json` `voice.terms`, such as “email” and “delivery timeline.”

The seven irreducible nouns: **Mailable** (source-level definition), **Message** (rendered email), **Delivery** (recipient/provider-specific send record), **Event** (observed fact, past tense), **InboundMessage** (received email pre-routing), **Mailbox** (inbound handler), **Suppression** (policy record blocking future sends).

Anymail event taxonomy verbatim: `:queued, :sent, :rejected, :failed, :bounced, :deferred, :delivered, :autoresponded, :opened, :clicked, :complained, :unsubscribed, :subscribed, :unknown` with `reject_reason ∈ :invalid | :bounced | :timed_out | :blocked | :spam | :unsubscribed | :other | nil`.

**Critical distinction:** `dispatch` ≠ `delivered`. Dispatch = handed to provider. Delivered = downstream accepted.

**Avoid in core:** "Email" alone (use Message/Delivery/Mailable), "Status" alone (use events + summary projection), "Notification" (drags toward multi-channel — that's out of scope).

## GSD Workflow

This project uses GSD (Get Shit Done) for planning + execution. Common entry points:

- **Plan a phase:** `/gsd-plan-phase <N>` (or `/gsd-discuss-phase <N>` first if you want context-gathering)
- **Execute a phase:** `/gsd-execute-phase <N>` after planning
- **Check progress:** `/gsd-progress`
- **Update state:** managed automatically; never edit `.planning/STATE.md` by hand

**Phases flagged for `/gsd-research-phase` before planning:**
- Phase 2 (Persistence + Tenancy) — `metadata jsonb` projections, orphan reconciliation, `:typed_struct`, status state machine
- Phase 4 (Webhook Ingest) — SendGrid ECDSA on OTP 27 `:crypto`, CachingBodyReader + Plug 1.18
- Phase 5 (Dev Preview LiveView) — `MailglassAdmin.Router` macro signature (prototype against `~/projects/sigra`), session cookie collision, daisyUI 5 + Tailwind v4 sans Node

Other phases (1, 3, 6, 7) plan directly from synthesis — patterns are 4-of-4 convergent across prior libs.

## Verification Policy — Shift Left, Zero Human UAT (D-52)

**Target zero owner verification/UAT.** This is a locked owner decision (D-52, reaffirmed 2026-10-27). The canonical rules live in `.planning/METHODOLOGY.md` § "Shift-Left Verification by Default". Read it before any plan, execute, or verify-work step, and don't re-ask the owner about it.

- Claude runs the evidence and closes UAT rows as `source: automated` with the covering test. Never present a "reply yes if this matches" checkpoint for anything a machine can observe.
- Must-NOT copy/control prohibitions are authored `verification: test`. Leftover judgment-tier `human_needed` rows become a mutation-proven contract test (template: `mailglass_admin/test/mailglass_admin/phase175_prohibition_contract_test.exs`). They are not handed to the owner.
- Recurring checks go into an existing merge-blocking lane. Admin tests are gated automatically by the full `mix verify.support_contract.admin`.
- Owner hand-off is limited to ship/no-ship, brand/visual identity, secrets/credentials/interactive login, and physical devices, each with a full-URL runbook.

## Decision Policy — Research-First, Decide, Escalate Rarely

This applies in **every** context — discuss/plan/spec phases **and** mid-execution, debugging, and release ceremonies. It is not limited to scoping workflows.

For any gray-area decision:

1. **Research first.** Spawn research subagent(s) (parallel, one per area) to investigate pros/cons/tradeoffs, what's idiomatic for this ecosystem (Elixir/Plug/Ecto/Phoenix), lessons + footguns from comparable successful libs (even cross-language), DX/UX implications, and what the `prompts/` research + `PROJECT.md` already settle. Don't punt the research to the user.
2. **Synthesize + decide.** Produce one coherent recommendation set where choices reinforce each other and the locked vision, then **proceed** with it. Document the decision + rationale (in CONTEXT.md / the plan / the commit) — never silently drop a decision.
3. **Escalate only genuinely strategic forks.** Ask the user ONLY when research leaves no clear winner AND the call is one a staff/architect engineer would personally want: ship-or-don't, license, vendor/framework lock-in that's expensive to reverse, brand/visual identity, or a public-API shape where the *project's own goals* (not ecosystem norms) decide and it could plausibly go either way. A strong idiomatic precedent settles it → research-and-lock, do not ask (even for irreversible public-API shape — see the `%InboundMessage{} :signals` precedent).
4. **Reversibility test before asking:** if it can be added/changed later without rip-out, just pick the recommended option. When in doubt, lean toward NOT asking — "one-shot a perfect set of recommendations." A wrong call is cheaper than breaking the user's flow; they can redirect mid-execution.

The fan-out lenses, model preference for lightweight subagents, cheap-checks-first, Docker lifecycle/cleanup, and CI/release speed-win rules are in **`.planning/AUTONOMOUS-PLAYBOOK.md`** — read it in every discuss, plan, execute, verify, CI/release and milestone audit/archive step, including `/gsd-autonomous` runs.

Encoded for GSD in `~/.claude/get-shit-done/USER-PROFILE.md` (advisor mode, `vendor_philosophy: opinionated` → `minimal_decisive`), in `.planning/config.json` `preferences.vendor_philosophy`, and in the user memory `feedback_research_driven_recommendations.md`. Persist multi-pass research under `.planning/research/` so it isn't regenerated.

## Commit & Branch Conventions

- **Conventional Commits enforced** (PR title check). Squash-merge workflow.
- `docs(state):` commit type for `.planning/STATE.md` updates — CI path filters skip them.
- **Hex publish only from a protected ref**, through `publish-hex.yml`'s protected exact candidate-digest dispatch. `HEX_API_KEY` is a repository secret referenced only by the three publish steps. Ordinary auto-merge on the release PR is disarmed (see `release-please.yml` "Arm auto-merge"); the merge proceeds only via a later protected exact candidate-digest dispatch. **There is no manual publish approval** (owner decision, 2026-12-10, a deliberate policy change that retired the `hex-publish` environment's `required_reviewers` rule and `scripts/release_approve.sh`): after the protected dispatch, `publish-hex.yml` runs straight from `gate-ci-green` through the `approve-release` job (an automated, environment-free checkpoint kept for graph and contract continuity) to the core→admin→inbound fan-out. The automated controls remain: repository-admin protected dispatch, exact candidate digest, ledger status checks, `ensure-live-ci-runs`/`gate-ci-green`, immutable tag SHA, and idempotency gating. Do not re-add a manual gate without a new owner decision.
- **All third-party GitHub Actions pinned to commit SHA.** Dependabot watches both `mix.lock` and `.github/workflows/`.

## Things Not To Do (the short list — full list in PITFALLS.md)

1. Don't use `Application.compile_env*` outside `Mailglass.Config`.
2. Don't UPDATE or DELETE `mailglass_events` rows — the trigger raises SQLSTATE 45A01 by design.
3. Don't put PII in telemetry metadata.
4. Don't call `Swoosh.Mailer.deliver/1` directly inside mailglass library code (use `Mailglass.Outbound.*`).
5. Don't recover from webhook signature failures — `Mailglass.SignatureError` raises with no recovery path.
6. Don't write to `mailglass_admin/priv/static/` without committing the rebuilt bundle; verify it with `mix mailglass_admin.assets.build --check`.
7. Don't pattern-match errors by message string. Match the struct.
8. Don't use `name: __MODULE__` to register singletons in library code.
9. Don't enable open/click tracking by default. Don't enable it on auth-carrying messages, ever.
10. Don't ship marketing-email features here. They're permanently out of scope.

## License

MIT across all sibling packages. Forever. (See PROJECT.md D-02.)

---
*Generated: 2026-04-21 from `.planning/` artifacts. "What This Is" + "Where to Look" refreshed 2026-05-22; current-state reconciled 2026-12-02 to live `mailglass` 2.7.0 / `mailglass_admin` 2.7.0 / `mailglass_inbound` 2.4.0 (v2.11 shipped on main + archived, no active milestone); release mechanics last reconciled 2026-09-17.*
