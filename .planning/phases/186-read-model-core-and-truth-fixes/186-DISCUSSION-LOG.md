# Phase 186: Discussion Log

Audit trail only. No owner questions were asked: CLAUDE.md Decision Policy and `.planning/AUTONOMOUS-PLAYBOOK.md` section 1 say to research, synthesize and lock, and the milestone research (`.planning/research/v2.12-delivery-absence/SUMMARY.md`) already settled each area. The two hard-to-reverse choices (result-map shape and the V07 index) are locked as: shape per CONTEXT.md, V07 decided by recorded EXPLAIN evidence.

## Decided autonomously

[auto] [Read model] - Q: "Module location and shape" -> Selected: "operator/delivery_absence.ex mirroring SupportSummary" (reversible technical - decided autonomously: rename inside one package before consumers exist)
[auto] [Read model] - Q: "Sample id cap" -> Selected: "20" (reversible technical - decided autonomously: constant behind an option)
[auto] [Truth fixes] - Q: "MG-REQ-B test approach" -> Selected: "rendered-output assertions, mutation-proven" (reversible technical - decided autonomously: test-only)
[auto] [Projection] - Q: "Fields to add" -> Selected: "dispatched_at only; delivered_at already projected" (reversible technical - decided autonomously: additive map key)

## Corrections found while scouting

- SEED-008 and two research files said `delivered_at` is missing from the projection; it is projected at `operator/deliveries.ex:144`.
- The `Outbound` moduledoc orphan-`:queued` claim was already corrected in v2.8; TRUTH-01 reduces to pointing it at the new finding and pinning it with a contract test.
- `content_test.exs` already asserts `mso-line-height-rule` and `max-width`; TRUTH-02 adds `text-decoration` and `width="600"` and the mutation proof.
