import Config

# Fake adapter for all test runs. Tests that exercise real-provider adapters
# inject {:ok, ...} return shapes via Mox in their own setup blocks.
config :mailglass,
  adapter: {Mailglass.Adapters.Fake, []}

# Phase 2: route mailglass's own Repo facade at Mailglass.TestRepo.
config :mailglass, repo: Mailglass.TestRepo

# Phase 133 (FACADE-01): the test suite runs against `public` (the pre-2.0
# default). Schema-isolation tests that exercise the `"mailglass"` schema
# override this in their own `setup` via Application.put_env + persistent_term
# erase. The dedicated FACADE-04 integration test creates the schema in-process.
config :mailglass, :schema, "public"

# Phase 2: single-tenant resolver by default. Adopters who need
# multi-tenancy override this to their own `@behaviour Mailglass.Tenancy` module.
config :mailglass, tenancy: Mailglass.Tenancy.SingleTenant

# TestRepo Postgres credentials. Honor MIX_TEST_PARTITION for parallel
# CI partitions; fall back to localhost with standard creds otherwise.
config :mailglass, Mailglass.TestRepo,
  username: System.get_env("POSTGRES_USER", "postgres"),
  password: System.get_env("POSTGRES_PASSWORD", "postgres"),
  hostname: System.get_env("POSTGRES_HOST", "localhost"),
  port: String.to_integer(System.get_env("POSTGRES_PORT") || System.get_env("PGPORT") || "5432"),
  database: "mailglass_test#{System.get_env("MIX_TEST_PARTITION")}",
  pool: Ecto.Adapters.SQL.Sandbox,
  pool_size: 10,
  # Test-only: `migration_test.exs` intentionally drops and recreates `citext`.
  # Unnamed statements avoid reusing prepared plans that still point at the
  # pre-drop type OID, which is what surfaces as `XX000 cache lookup failed for
  # type NNNNNN` / `0A000 cached plan must not change result type` later in the
  # suite. Production adopters should keep their own repo default here.
  prepare: :unnamed,
  # `migration_test.exs` drops and recreates the citext extension to prove
  # the down/up round-trip. The fresh OID makes the Postgrex TypeServer's
  # cached type info stale, surfacing as
  # `(Postgrex.Error) XX000 cache lookup failed for type NNNNNN` on the
  # next query that touches `mailglass_suppressions.address` (:citext)
  # from a test file running after migration_test.exs. Auto-disconnecting
  # on `:internal_error` forces the affected connection to reconnect
  # (triggering a fresh type bootstrap) on its next use — test-only;
  # production adopters tune this per their failover policy.
  disconnect_on_error_codes: [:internal_error]

# Phase 3: default to the Ecto store in tests; tests that need ETS speed
# override per-test via @tag or call Application.put_env/3 in setup.
config :mailglass,
  suppression_store: Mailglass.SuppressionStore.Ecto,
  async_adapter: :oban

# Phase 3 Plan 08: tracking config required so TrackingOnMailer (Criterion 4 positive case)
# passes boot validation and Tracking.endpoint/0 resolves without raising.
# :endpoint is read by Tracking.endpoint/0 via Application.get_env(:mailglass, :tracking)[:endpoint]
# but the NimbleOptions schema does not yet include it as a key — use :adapter_endpoint
# (the second resolution fallback) to stay within the validated schema.
config :mailglass,
  adapter_endpoint: "mailglass-test-endpoint"

config :mailglass, :tracking,
  host: "localhost:4000",
  salts: ["test-salt"]

# Suppress the boot-time "Oban not loaded" warning in test output.
config :logger, level: :warning
