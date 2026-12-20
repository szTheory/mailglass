defmodule MailglassAdmin.TestSupport.OperatorBrowserServer do
  @moduledoc false

  alias MailglassAdmin.TestSupport.{AdminBootstrap, OperatorFixtures}
  alias MailglassAdmin.TestSupport.BrowserTimeoutEvidence
  # The browser server runs on a regular connection pool, not the Ecto sandbox.
  # It resets the database per scenario, and a shared sandbox owner could be
  # lost when a LiveView async query was killed mid-flight, stranding the pool
  # in :manual for every later request (Phase 163 measured the same class of
  # ownership failure).

  # Step-by-step IO.puts so a CI hang surfaces the exact stage that blocks
  # (DB create, migration, endpoint start, fixtures). Without these prints
  # the lane appears to silently freeze for 120s before Playwright's
  # webServer poller times out.
  def run! do
    started_at_ms = System.monotonic_time(:millisecond)
    log_stage(started_at_ms, "booting")

    port =
      System.get_env("BROWSER_SERVER_PORT", "4101")
      |> String.to_integer()

    log_stage(started_at_ms, "starting_mailglass_app", "port=#{port}")
    {:ok, _} = Application.ensure_all_started(:mailglass)

    log_stage(started_at_ms, "mailglass_started")
    # The endpoint starts during setup_all, before the browser fixtures are
    # ready. Keep the Playwright readiness probe closed until the initial seed
    # has completed. The browser server uses a regular connection pool: it
    # resets the database per scenario, and a long-lived server does not need
    # sandbox ownership (an async task killed mid-query would otherwise
    # disconnect the shared sandbox connection and strand the pool in :manual).
    Application.put_env(:mailglass_admin, :operator_browser_server_ready?, false)
    AdminBootstrap.setup_all(port: port, server: true, pool: :connection, ensure_repo: true)

    log_stage(started_at_ms, "admin_bootstrap_complete")
    OperatorFixtures.seed_browser_scenario!()
    Application.put_env(:mailglass_admin, :operator_browser_server_ready?, true)
    log_stage(started_at_ms, "fixtures_seeded", "scenario=default")

    url =
      "http://127.0.0.1:#{port}/dev/mail/operator?tenant_id=#{OperatorFixtures.tenant_id()}"

    # Diagnose-on-boot: confirm the cowboy listener is actually bound to the
    # port before we print "ready". The previous CI runs reached the "ready"
    # print but Playwright still timed out on the webServer poll, which can
    # only happen if either (a) the cowboy listener never bound, or (b) the
    # specific URL Playwright polls (/ops/browser-login) differs from what
    # the endpoint serves. The probe below opens a TCP socket to 127.0.0.1:port
    # and reports the result in the boot log.
    case :gen_tcp.connect(~c"127.0.0.1", port, [:binary, active: false], 2_000) do
      {:ok, sock} ->
        :gen_tcp.close(sock)
        log_stage(started_at_ms, "tcp_probe_ok", "port=#{port}")

      {:error, reason} ->
        log_stage(started_at_ms, "tcp_probe_failed", "reason=#{inspect(reason)}")
    end

    # Also probe both URL paths Playwright might be polling so we can tell
    # whether the route is wired correctly.
    for path <- ["/ops/browser-ready", "/ops/browser-login?tenant_id=browser-tenant"] do
      probe_url = "http://127.0.0.1:#{port}#{path}"

      try do
        :inets.start()
        :ssl.start()

        case :httpc.request(:get, {String.to_charlist(probe_url), []}, [autoredirect: false], []) do
          {:ok, {{_, status, _}, _, _}} ->
            log_stage(started_at_ms, "http_probe", "path=#{path} status=#{status}")

          {:error, reason} ->
            log_stage(
              started_at_ms,
              "http_probe_failed",
              "path=#{path} reason=#{inspect(reason)}"
            )
        end
      rescue
        e ->
          log_stage(started_at_ms, "http_probe_crashed", "path=#{path} reason=#{inspect(e)}")
      end
    end

    log_stage(started_at_ms, "ready", "url=#{url}")
    Process.sleep(:infinity)
  end

  defp log_stage(started_at_ms, stage, details \\ nil) do
    elapsed_ms = System.monotonic_time(:millisecond) - started_at_ms
    suffix = if details, do: " #{details}", else: ""

    BrowserTimeoutEvidence.record(stage, elapsed_ms)
    IO.puts("[operator-browser-server] stage=#{stage} elapsed_ms=#{elapsed_ms}#{suffix}")
  end
end
