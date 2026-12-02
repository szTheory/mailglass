# Scoped Docker cleanup record

- Scope: the 11 stopped `mailglass-phase173-review-*` Compose projects from archived v2.9 Phase 173.
- Removed: 22 stopped containers, 143 project-labeled volumes, 11 project networks, and 11 task-only image tags. All target image objects are absent afterward. The images had 0 unique layer bytes; shared layers were retained.
- Docker's volume accounting reported 2,292,456,080 bytes across those volumes before cleanup and none afterward.
- Ownership checks found no outside container users of the target volumes or images. The `mailglass-demo` and `mailglass-storybook-review` container identities and states match the baseline. Unrelated networks also match.
- **Unrelated inventory changed during the cleanup window:** 2 stopped containers, 4 image records, and 4 volumes disappeared. The containers were `rendro-rust-toolchain` and `rendro-phase136-p15-gate`; the volume names are recorded in `after.json`. The cleanup commands used only IDs, tags, names, and labels from the Phase 173 baseline, and did not target those resources. Their cause is unverified. No further resources were removed.

Before inventory SHA-256: `77780fbe309394fc2467cf23776cbff03780995ebe12f7a5a97454d974aac17f`
After inventory SHA-256: `e0fa5395fb108212cba269492dafc9621df1c8e2142d66ce6ab610426b8af8c7`
