# Deferred Items

- The Task 2 Admin suite emitted the existing warning that `MailglassDemo.QuickViewScenarios` is not included in any boundary (`reference/persona_spec/quick_view_scenarios.ex:0`). No related source was changed; assign its boundary ownership in a separate cleanup.
- The required root docs suite still reports the existing skipped Phase 38 prepublish-proof contract (`test/mailglass/docs_contract_test.exs:812`). Its original artifact was archived and the current release record has a different section structure; keep the test skip until its assertions are intentionally re-pinned.
- The best-effort `gsd windows append` for that skipped test could not update `.planning/WINDOWS.md` because its rendered table and fenced JSON disagree for existing row 48. The ledger was left untouched; repair that pre-existing inconsistency before retrying the append.
- Inbound ExDoc still warns that `mailglass_inbound/README.md` and `mailglass_inbound/docs/inbound-install.md` link to a compatibility guide outside the package (`../guides/compatibility-and-deprecations.md` / `../../guides/compatibility-and-deprecations.md`). The generated docs build succeeds, but those package-relative links remain broken; defer link repair to a docs-specific follow-up.
- The Admin and Inbound ExDoc builds also emit existing warnings for links to hidden internal modules/functions. The builds and generated-output contracts pass; public/internal documentation boundary cleanup is outside this plan's casing and brand-surface scope.

- **Resolution:** All five concerns are closed: QuickViewScenarios now has an explicit Boundary; the Phase 38 contract skip is reactivated against archived proof; WINDOWS row 48 matches its JSON ledger; package compatibility links resolve within package docs; hidden Admin and Inbound ExDoc links were rewritten and the warnings-as-errors docs build passes.
- **Status:** resolved
