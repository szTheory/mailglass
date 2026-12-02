---
id: SEED-261125-3n1
status: dormant
planted: 2026-11-25
planted_during: v2.11, during Phase 185 planning
trigger_when: after the admin (operator) UI is in a good state (v2.11 closed), when scoping the next milestone or any work on agent access, a CLI or a remote API
scope: CLI plus authenticated API for LLM agent access, likely milestone-sized (unvalidated agent estimate)
---

# SEED-261125-3n1: Agent-facing CLI and authenticated API

## Owner's words (verbatim)

> btw i just had an idea Record this in your opengsd second brain slash LLM wiki,
> high signal edits with Providence. I think this is an opengsd seed planted. We
> should have a CLI for this, kind of like GH CLI for GitHub and some of these
> other CLIs. This will make our library more accessible to LLM agents. So then,
> like, for example, if there's issues with. Like we have this admin slash operator
> UI. And I want to get that in a nice spot first. But then we should have, I
> guess, like an API that you can connect with. Using JWT or some kind of OAuth
> thing. So basically, then an LLM could authenticate, once you authenticate, Then
> LLM could automatically diagnose and fix issues. And all of the CLI stuff would
> follow our jobs to be done and user personas for this library.

## Provenance

Owner message on 2026-11-25 in Claude Code session `018a5822-e4ab-4fd8-b60e-aece9af3e25c`, sent while `/gsd-plan-phase 185` was running. Repo `main` at `224903c0`. Captured by a subagent the same day. "Providence" in the quote means provenance.

## Idea

- A CLI modeled on GitHub's `gh`, to make the library accessible to LLM agents.
- Motivating example: when there are issues, tied to the admin/operator UI. The dictation breaks mid-sentence, so that link is an agent reading.
- Admin/operator UI first: "get that in a nice spot first."
- Then an API to connect to, authenticated by JWT or "some kind of OAuth." The owner did not choose one.
- An authenticated LLM could "automatically diagnose and fix issues."
- CLI commands follow the library's jobs-to-be-done and user personas.

## Why This Matters

The owner ties this to making the library usable by LLM agents, with the operator UI first. Diagnosing is a read; fixing is a write, and writes meet the adopter-owned auth seam (see the conflicts below).

## When to Surface

After v2.11 closes with the admin UI in a good state, when scoping the next milestone, or when work touches agent access, a CLI, or a remote API. Read PROJECT.md Out of Scope first.

## Open questions (agent-added, undecided; not from the owner)

1. Diagnosis only, or may an agent also replay, suppress, or fix?
2. Which authorization scopes apply, and how are agent actions audited?
3. Does a token carry a tenant, and does it honor the host's Account checks?
4. Who issues and validates JWT or OAuth tokens, given authentication is adopter-owned?
5. Does the CLI wrap the existing Mix tasks (mail.doctor, mailglass.reconcile), call a new API, or both?
6. What recipient and body data may an agent read? CLAUDE.md's PII rule covers telemetry only.

## Breadcrumbs

- `lib/mix/tasks/mail.doctor.ex`: DNS-only deliverability check for one domain.
- `lib/mix/tasks/mailglass.reconcile.ex`: manual orphan reconciliation sweep.
- `lib/mix/tasks/mailglass.suppressions.resync.ex`: rebuilds one tenant's suppressions from event history.
- `mailglass_inbound/lib/mix/tasks/mailglass.inbound.doctor.ex` and `mailglass.inbound.replay.ex`: inbound config checks and replay.
- `lib/mailglass/operator/deliveries.ex`: tenant-scoped read model; siblings in `lib/mailglass/operator/`.
- `mailglass_admin/lib/mailglass_admin/router.ex`: `mailglass_operator_routes/2`; `:auth` is adopter-owned.
- `mailglass_admin/lib/mailglass_admin/auth.ex`: the `MailglassAdmin.Auth` behaviour.
- `mailglass_admin/lib/mailglass_admin/operator/mount.ex`: internal on_mount hook that calls that behaviour.
- `mailglass_admin/lib/mailglass_admin/operator_live.ex`: operator dashboard.
- `guides/jobs.md`: adopter jobs-to-be-done, current as of 2026-06-02.
- `.planning/research/JTBD-COVERAGE.md`: gap map; its banner marks it stale.
- `reference/persona_spec/personas.ex`: `MailglassDemo.Personas` cohort spec.
- `.planning/research/ui-quality-engine/PERSONAS-DESIGN.md`: persona and job review.
- `prompts/mailer-domain-language-deep-research.md`: domain vocabulary source (per CLAUDE.md).
- `.planning/seeds/SEED-261010-gad-operator-date-range-and-live-filters.md`: operator UI seed; format reference.
- `.planning/seeds/SEED-261010-hjp-inbound-filters-auto-apply-and-live-search.md`: inbound UI seed.
- `.planning/seeds/SEED-003-ecosystem-integrations.md`: archived, deferred integrations.
- `.planning/todos/2026-10-28-operator-account-switch-skips-host-auth.md`: host-owned `authorize(:operator_access, ...)` re-check.

Prior decisions (no earlier agent-facing CLI or API plan found):
- `.planning/PROJECT.md` 339-340: "do not absorb notification policy, authentication, billing, support, mobile activation, or SRE ownership into Mailglass." Also 193: "Sigra owns auth token semantics."
- `mailglass_admin/lib/mailglass_admin/auth.ex` line 7: "the stable adopter-owned auth seam for `mailglass_admin`."
- `.planning/PROJECT.md` 1130 and 1158: "Keep Account membership policy with the host."; "Preserve host-owned access checks".
- `mailglass_inbound/docs/api_stability.md` line 156 (deferred): "public replay API and public replay rerouting controls." Conflicts with agent-triggered replay.
- `.planning/PROJECT.md` 1058: "we don't run hosted infrastructure." Conflicts only if the API is hosted by Mailglass.
- Related, not in tension: `.planning/research/JTBD-COVERAGE.md` line 155, "Operate inbound from CLI/runtime tooling" (Planned-v1.2).
