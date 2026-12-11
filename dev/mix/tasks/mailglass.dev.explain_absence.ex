defmodule Mix.Tasks.Mailglass.Dev.ExplainAbsence do
  use Boundary, classify_to: Mailglass
  use Mix.Task

  # Mailglass.TestRepo is defined in test/support, which the default :dev
  # compile does not include. It is referenced only as an atom.
  @compile {:no_warn_undefined, [Mailglass.TestRepo]}

  @shortdoc "Measure the delivery absence read queries at scale and record the index decision"

  @moduledoc """
  Seeds a dedicated scratch database, runs EXPLAIN ANALYZE and timing for the
  delivery absence read queries, applies the mechanical index decision rule and
  writes the evidence report.

  ## Usage

      MIX_ENV=test MIX_TEST_PARTITION=_explain_186 mix mailglass.dev.explain_absence

  Options: `--rows` (tenant-a rows, default 1_000_000), `--noise-rows`
  (default 200_000), `--runs` (default 5, minimum 3), `--out` (report path),
  `--keep-db` (skip the drop; the report then carries no Cleanup evidence).

  ## Decision rule

  Add the `(tenant_id, dispatched_at DESC)` index only when the
  dispatched-unconfirmed count query p50 exceeds 250 ms, or its heap filter
  removes more than half of the rows fetched. Otherwise skip. The stuck-queued
  figures are reported and never change the decision.

  Both outcomes exit 0; the decision lives in the report line. Non-zero exit is
  reserved for failures. The `Cleanup:` report line is local self-attested
  evidence: this task dropped the database and then queried `pg_database` from a
  separate connection. It is not CI-attested. The task never touches
  `mailglass_test`, Docker or any shared database.
  """

  alias Ecto.Adapters.SQL

  @tenant "tenant-a"
  @as_of ~U[2026-12-10 12:00:00.000000Z]
  @generous_timeout 300_000
  @p50_threshold_ms 250
  @removal_threshold 0.5
  @default_out ".planning/research/v2.12-delivery-absence/EXPLAIN-186.md"
  @query_keys [
    :dispatched_unconfirmed_count,
    :dispatched_unconfirmed_sample,
    :stuck_queued_count,
    :stuck_queued_sample
  ]

  # ---- pure helpers (unit tested) ----

  @doc false
  def decide(%{candidate: cand} = measured) do
    ratio = removal_ratio(cand)
    stuck_ratio = measured |> Map.get(:stuck_queued, %{}) |> removal_ratio()

    cond do
      cand.p50_ms > @p50_threshold_ms ->
        {:add_v07, "candidate p50 #{fmt(cand.p50_ms)} ms > #{@p50_threshold_ms} ms"}

      is_number(ratio) and ratio > @removal_threshold ->
        {:add_v07,
         "heap filter removed #{fmt(ratio)} of fetched rows > #{@removal_threshold} (candidate p50 #{fmt(cand.p50_ms)} ms)"}

      true ->
        {:skip,
         "candidate p50 #{fmt(cand.p50_ms)} ms <= #{@p50_threshold_ms} ms and removal ratio " <>
           "#{ratio_text(ratio)} <= #{@removal_threshold}; stuck-queued ratio " <>
           "#{ratio_text(stuck_ratio)} (informational only)"}
    end
  end

  defp removal_ratio(%{removed: removed, rows: rows})
       when is_number(removed) and is_number(rows) and removed + rows > 0,
       do: removed / (removed + rows)

  defp removal_ratio(_), do: nil

  defp ratio_text(nil), do: "n/a"
  defp ratio_text(ratio), do: fmt(ratio)

  defp fmt(n) when is_float(n), do: :erlang.float_to_binary(n, decimals: 2)
  defp fmt(n), do: to_string(n)

  # Pairs every `Rows Removed by Filter` line with the `rows=` of the plan node it
  # belongs to (the nearest node line above it), then reports the pair of the node
  # with the largest removal. Both numbers are per-loop figures from one node, so
  # the ratio is never computed over mixed populations.
  @doc false
  def parse_filter_stats(text) when is_binary(text) do
    {pairs, _} =
      text
      |> String.split("\n")
      |> Enum.reduce({[], nil}, fn line, {acc, node_rows} ->
        cond do
          m = Regex.run(~r/actual time=[\d.]+\.\.[\d.]+ rows=(\d+)/, line) ->
            {acc, String.to_integer(List.last(m))}

          m = Regex.run(~r/Rows Removed by Filter:\s*(\d+)/, line) ->
            {[%{removed: String.to_integer(List.last(m)), rows: node_rows} | acc], node_rows}

          true ->
            {acc, node_rows}
        end
      end)

    case pairs do
      [] -> %{removed: nil, rows: nil}
      _ -> Enum.max_by(pairs, & &1.removed)
    end
  end

  @doc false
  def safe_database?(name) when is_binary(name) do
    name != "mailglass_test" and String.contains?(name, "explain")
  end

  def safe_database?(_), do: false

  @doc false
  def cleanup_line(name, 0) when is_binary(name),
    do: {:ok, "Cleanup: dropped #{name}; pg_database count after drop: 0"}

  def cleanup_line(name, count),
    do: {:error, "drop of #{inspect(name)} not verified (pg_database count: #{inspect(count)})"}

  @doc false
  def exit_status({:skip, _}), do: 0
  def exit_status({:add_v07, _}), do: 0
  def exit_status({:error, _}), do: 1
  def exit_status(_), do: 1

  # ---- task ----

  @impl Mix.Task
  def run(argv) do
    {opts, _, _} =
      OptionParser.parse(argv,
        strict: [
          rows: :integer,
          noise_rows: :integer,
          runs: :integer,
          out: :string,
          keep_db: :boolean
        ]
      )

    rows = Keyword.get(opts, :rows, 1_000_000)
    noise = Keyword.get(opts, :noise_rows, 200_000)
    runs = opts |> Keyword.get(:runs, 5) |> max(3)
    out = Keyword.get(opts, :out, @default_out)
    keep_db? = Keyword.get(opts, :keep_db, false)

    Mix.Task.run("app.config")

    unless Code.ensure_loaded?(Mailglass.TestRepo) do
      fail!("Mailglass.TestRepo is not compiled; run with MIX_ENV=test")
    end

    {:ok, _} = Application.ensure_all_started(:ecto_sql)
    {:ok, _} = Application.ensure_all_started(:postgrex)

    config = Application.get_env(:mailglass, Mailglass.TestRepo)
    name = Keyword.fetch!(config, :database)

    unless safe_database?(name) do
      fail!(
        "refusing to run against database #{inspect(name)}; use MIX_TEST_PARTITION=_explain_186"
      )
    end

    case Ecto.Adapters.Postgres.storage_up(config) do
      :ok -> :ok
      {:error, :already_up} -> :ok
      {:error, other} -> fail!("storage_up failed: #{inspect(other)}")
    end

    Application.put_env(
      :mailglass,
      Mailglass.TestRepo,
      Keyword.put(config, :pool, DBConnection.ConnectionPool)
    )

    migrations_path = :code.priv_dir(:mailglass) |> Path.join("repo/migrations")

    {:ok, results, _} =
      Ecto.Migrator.with_repo(Mailglass.TestRepo, fn repo ->
        sql!(repo, "CREATE EXTENSION IF NOT EXISTS citext SCHEMA public")
        Ecto.Migrator.run(repo, migrations_path, :up, all: true, log: false)

        server_version = sql!(repo, "SHOW server_version").rows |> hd() |> hd()

        Enum.map([{:a, 365}, {:b, 30}], fn {scenario, span_days} ->
          sql!(repo, "TRUNCATE mailglass_deliveries")
          seed(repo, rows, noise, span_days)
          sql!(repo, "VACUUM ANALYZE mailglass_deliveries")
          measure(repo, scenario, span_days, runs)
        end)
        |> then(&%{server_version: server_version, scenarios: &1})
      end)

    outcome = decide(candidate_measure(results))

    report = render(results, outcome, rows, runs)
    File.mkdir_p!(Path.dirname(out))
    File.write!(out, report)

    cleanup =
      if keep_db? do
        "Cleanup: skipped (--keep-db)"
      else
        drop_and_verify!(config, name)
      end

    File.write!(out, report <> "\n" <> cleanup <> "\n")

    case outcome do
      {:skip, why} ->
        Mix.shell().info("V07 decision: skip (#{why})")

      {:add_v07, why} ->
        Mix.shell().info(
          "V07 decision: add (recorded; migration ships in its own reviewed phase) #{why}"
        )
    end

    case exit_status(outcome) do
      0 -> :ok
      n -> exit({:shutdown, n})
    end
  end

  defp fail!(msg) do
    Mix.shell().error(msg)
    exit({:shutdown, 1})
  end

  defp sql!(repo, sql, params \\ []),
    do: SQL.query!(repo, sql, params, timeout: @generous_timeout)

  # The decision is taken on the candidate query of the worse scenario (highest p50).
  defp candidate_measure(%{scenarios: scenarios}) do
    scenarios
    |> Enum.map(fn s ->
      %{
        candidate: Map.take(s.queries.dispatched_unconfirmed_count, [:p50_ms, :removed, :rows]),
        stuck_queued: Map.take(s.queries.stuck_queued_count, [:p50_ms, :removed, :rows])
      }
    end)
    |> Enum.max_by(& &1.candidate.p50_ms)
  end

  defp drop_and_verify!(config, name) do
    case Ecto.Adapters.Postgres.storage_down(Keyword.put(config, :force_drop, true)) do
      :ok -> :ok
      {:error, :already_down} -> :ok
      {:error, other} -> raise "storage_down failed: #{inspect(other)}"
    end

    {:ok, _} = Application.ensure_all_started(:postgrex)

    {:ok, conn} =
      Postgrex.start_link(
        hostname: config[:hostname],
        port: config[:port],
        username: config[:username],
        password: config[:password],
        database: "postgres"
      )

    count =
      try do
        %{rows: [[c]]} =
          Postgrex.query!(conn, "SELECT count(*) FROM pg_database WHERE datname = $1", [name],
            timeout: 60_000
          )

        c
      after
        GenServer.stop(conn)
      end

    case cleanup_line(name, count) do
      {:ok, line} -> line
      {:error, msg} -> raise msg
    end
  end

  # ---- seeding ----

  defp seed(repo, rows, noise, span_days) do
    total = rows + noise
    as_of = "TIMESTAMP '2026-12-10 12:00'"

    repo.checkout(
      fn ->
        sql!(repo, "DROP TABLE IF EXISTS explain_seed_s")

        sql!(
          repo,
          """
          CREATE TEMP TABLE explain_seed_s AS
            SELECT g, #{as_of} - (random() * #{span_days} * interval '1 day') AS t
            FROM generate_series(1, #{total}) g
          """
        )

        sql!(
          repo,
          """
          INSERT INTO mailglass_deliveries (id, tenant_id, mailable, stream, recipient,
            recipient_domain, provider, last_event_type, last_event_at, terminal,
            dispatched_at, delivered_at, metadata, inserted_at, updated_at, status)
          SELECT gen_random_uuid(),
            CASE WHEN g <= #{rows} THEN '#{@tenant}' ELSE 'noise-' || (g % 20) END,
            'M', 'transactional', 'u' || g || '@x.test', 'x.test', 'postmark',
            CASE WHEN st THEN 'dispatched' WHEN g % 50 = 0 THEN 'bounced'
                 WHEN g % 7 = 0 THEN 'opened' ELSE 'delivered' END,
            t + interval '5 seconds', (g % 50 = 0 AND NOT st), t,
            CASE WHEN st OR g % 50 = 0 THEN NULL ELSE t + interval '5 seconds' END,
            '{}', t - interval '1 second', t, 'sent'
          FROM (SELECT g, t,
                  (t > #{as_of} - interval '12 days' AND g % 10 <> 0) AS st
                FROM explain_seed_s) x
          """
        )

        sql!(
          repo,
          """
          INSERT INTO mailglass_deliveries (id, tenant_id, mailable, stream, recipient,
            recipient_domain, provider, last_event_type, last_event_at, terminal,
            dispatched_at, delivered_at, metadata, inserted_at, updated_at, status)
          SELECT gen_random_uuid(), '#{@tenant}', 'M', 'transactional',
            'q' || n || '@x.test', 'x.test', 'postmark', 'queued',
            #{as_of} - (n * interval '1 minute') - interval '1 hour', false, NULL, NULL,
            '{}', #{as_of} - (n * interval '1 minute') - interval '1 hour',
            #{as_of} - (n * interval '1 minute') - interval '1 hour', 'queued'
          FROM generate_series(1, 40) n
          """
        )

        sql!(repo, "DROP TABLE explain_seed_s")
      end,
      timeout: @generous_timeout
    )
  end

  # ---- measurement ----

  defp measure(repo, scenario, span_days, runs) do
    queries = Mailglass.Operator.DeliveryAbsence.explain_queries(tenant_id: @tenant, as_of: @as_of)

    per_query =
      Map.new(@query_keys, fn key ->
        query = Map.fetch!(queries, key)
        prefixed = Ecto.Query.put_query_prefix(query, Mailglass.Config.schema())

        plan =
          SQL.explain(repo, :all, prefixed, analyze: true, timeout: @generous_timeout)

        stats = parse_filter_stats(plan)
        times = for _ <- 1..runs, do: time_ms(fn -> run_query(key, query) end)
        [cold | warm] = times

        {key,
         Map.merge(stats, %{
           plan: plan,
           runs_ms: times,
           cold_ms: cold,
           p50_ms: p50(warm)
         })}
      end)

    read_times =
      for _ <- 1..runs,
          do:
            time_ms(fn ->
              Mailglass.Operator.DeliveryAbsence.read_tenant(tenant_id: @tenant, as_of: @as_of)
            end)

    %{
      scenario: scenario,
      span_days: span_days,
      tenant_rows: count!(repo, "WHERE tenant_id = '#{@tenant}'"),
      total_rows: count!(repo, ""),
      queries: per_query,
      read_tenant_ms: read_times
    }
  end

  defp count!(repo, where) do
    sql!(repo, "SELECT count(*) FROM mailglass_deliveries #{where}").rows |> hd() |> hd()
  end

  defp run_query(key, query) when key in [:dispatched_unconfirmed_count, :stuck_queued_count],
    do: Mailglass.Repo.one(query, timeout: @generous_timeout)

  defp run_query(_key, query), do: Mailglass.Repo.all(query, timeout: @generous_timeout)

  defp time_ms(fun) do
    {us, _} = :timer.tc(fun)
    Float.round(us / 1000, 2)
  end

  defp p50([]), do: 0.0

  defp p50(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 1,
      do: Enum.at(sorted, mid),
      else: Float.round((Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2, 2)
  end

  # ---- report ----

  defp render(results, {kind, why}, rows, runs) do
    decision_word = if kind == :skip, do: "skip", else: "add"

    scenario_sections =
      Enum.map_join(results.scenarios, "\n", fn s ->
        query_sections =
          Enum.map_join(@query_keys, "\n", fn key ->
            q = s.queries[key]

            """
            #### #{key}

            - runs (ms): #{Enum.map_join(q.runs_ms, ", ", &fmt/1)}
            - cold first run (ms): #{fmt(q.cold_ms)}
            - warm p50 (ms): #{fmt(q.p50_ms)}
            - rows removed by filter vs returned: #{inspect(q.removed)} vs #{inspect(q.rows)}

            ```
            #{q.plan}
            ```
            """
          end)

        """
        ### Scenario #{String.upcase(to_string(s.scenario))} (spread over #{s.span_days} days)

        - tenant-a rows: #{s.tenant_rows}
        - total rows: #{s.total_rows}
        - read_tenant/1 end to end (ms): #{Enum.map_join(s.read_tenant_ms, ", ", &fmt/1)}

        #{query_sections}
        """
      end)

    """
    # EXPLAIN-186: delivery absence read model cost

    server_version: #{results.server_version}
    date: #{Mailglass.Clock.utc_now() |> DateTime.to_date()}
    requested tenant-a rows: #{rows}; runs per query: #{runs}
    as_of: #{DateTime.to_iso8601(@as_of)}

    V07 decision: #{decision_word} (rule: add if candidate p50 > #{@p50_threshold_ms} ms or filter removes > #{@removal_threshold} of fetched rows; #{why})

    ## Measurements

    #{scenario_sections}
    ## Caveats

    - Single local server, warm cache, no concurrent write load.
    - Numbers are indicative: local Postgres version above; CI uses Postgres 16.
    - Rows removed and rows are per-loop figures from EXPLAIN ANALYZE; parallel plans report per-worker averages.
    - The decision uses the scenario with the higher candidate p50. The stuck-queued ratio is informational; a partial index on status queued is a later option and is not shipped.
    - The Cleanup line below is local self-attested evidence (the task that dropped the database also wrote it); it is not CI-attested.
    """
  end
end
