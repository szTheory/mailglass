---
created: 2026-11-18
source: Scrypath handoff verification; upstream Ecto GHSA-cxjx-vmm2-qr8r
completed: 2026-12-10
status: completed
---

# Update the reference host's vulnerable Ecto lock and cover reference Mix apps

`reference/host_app/mix.lock` pins Ecto 3.14.0. Upstream [GHSA-cxjx-vmm2-qr8r](https://github.com/elixir-ecto/ecto/security/advisories/GHSA-cxjx-vmm2-qr8r) affects Ecto versions before 3.14.3. This confirms an affected dependency artifact; reachability of request-controlled JSON-path or `splice/1` queries in the reference host has not been audited.

**Provenance:** Scrypath handoff, 2026-11-18, plus the Ecto advisory. **Evidence:** V (advisory) + R (lock/config). **Verification:** confirmed affected lock; exploitability in this app is not checked.

Other current locks (root, Admin, Inbound, and demo) pin Ecto 3.14.3. `.github/dependabot.yml` has Mix update entries for root, Admin, and Inbound, but none for `reference/host_app` or `reference/demo_app`, so future drift in those consumer apps is not covered by Mix Dependabot updates.

## Follow-up

- Update `reference/host_app/mix.lock` to Ecto 3.14.3 or later, keeping the compatible `ecto_sql` constraint.
- Add weekly Mix Dependabot entries for `/reference/host_app` and `/reference/demo_app`.
- Check the exact lock diffs and run the reference-host dependency audit/consumer contract before closing.

Do not describe the reference host as exploitable until its query inputs and routes have been checked. The separate [Plug GHSA-qj4r-jh2r-rw3f](https://github.com/elixir-plug/plug/security/advisories/GHSA-qj4r-jh2r-rw3f) is fixed at 1.20.4 in all five Mix locks.

## Resolution (2026-12-10)

All five Mix locks resolve Ecto 3.15.0 (host_app via #360, which also fixed the inconsistent ecto/ecto_sql pair Dependabot proposed in #349). `.github/dependabot.yml` has one grouped Mix entry covering root, Admin, Inbound, `reference/host_app` and `reference/demo_app` (#347), and `mix hex.audit` is clean in all five directories.
