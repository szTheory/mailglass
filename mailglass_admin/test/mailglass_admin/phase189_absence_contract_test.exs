defmodule MailglassAdmin.Phase189AbsenceContractTest do
  @moduledoc """
  Machine-checked form of the Phase 189 must-NOT prohibitions for the delivery
  absence surface (ABSS-03).

    * The all-clear ("No issues found") is reachable only for a confirmed
      flowing verdict with a known-zero queued count, and its literal exists
      once, behind both predicates.
    * Every failure shape reads as unavailable and never as healthy.
    * No read crosses Accounts: the readers are called only through two guarded
      helpers with one Account id taken from a binary.
    * The card copy avoids internal vocabulary and carries no all-clear for a
      non-flowing verdict; links appear only where they belong.

  The "detectors have teeth" block feeds every pattern set and source detector
  a known violation and a known clean fixture, so a pass is not vacuous.
  Positive behavior (list parity, stale-result discard, link hrefs) stays in
  the operator test files; this file only owns the prohibitions. It runs in the
  merge-blocking admin lane (`mix verify.support_contract.admin`).
  """

  use MailglassAdmin.LiveViewCase, async: false

  alias Mailglass.Operator.DeliveryAbsence
  alias MailglassAdmin.Operator.HealthOverview
  alias MailglassAdmin.TestSupport.AbsenceLive
  alias MailglassAdmin.TestSupport.OperatorFixtures

  @lib_root Path.expand("../../lib", __DIR__)
  @health_overview Path.join(@lib_root, "mailglass_admin/operator/health_overview.ex")
  @operator_live Path.join(@lib_root, "mailglass_admin/operator_live.ex")
  @literal "No issues found"

  @card "[data-testid='operator-health-absence']"
  @status "[data-testid='operator-health-status']"

  @checked_at ~U[2026-10-28 12:00:00Z]
  @queued_zero %{count: 0, lookback_hours: 720}

  @all_clear_claims [
    ~r/no issues/i,
    ~r/no problems/i,
    ~r/all clear/i,
    ~r/\bhealthy\b/i,
    ~r/\bsafe\b/i
  ]

  @internal_vocabulary [
    ~r/\bdispatched\b/i,
    ~r/\bunconfirmable\b/i,
    ~r/\bstalled\b/i,
    ~r/\bsilent\b/i,
    ~r/\borphan/i,
    ~r/oops|whoops|uh oh|something went wrong/i
  ]

  # ---------------------------------------------------------------------------
  # Detectors have teeth
  # ---------------------------------------------------------------------------

  describe "detectors have teeth (fail-first proof)" do
    test "the all-clear patterns reject known all-clear claims and accept clean copy" do
      for violation <- [
            "No issues found",
            "No problems detected",
            "All clear",
            "Your delivery looks healthy",
            "This Account is safe"
          ] do
        assert violations(violation, @all_clear_claims) != [], inspect(violation)
      end

      assert violations("Delivery reports are arriving. 3 emails queued.", @all_clear_claims) ==
               []
    end

    test "the vocabulary patterns reject internal words and accept plain copy" do
      for violation <- [
            "The email was dispatched",
            "Delivery is unconfirmable",
            "Reports stalled",
            "The Account is silent",
            "An orphan event",
            "Oops, try again",
            "Something went wrong"
          ] do
        assert violations(violation, @internal_vocabulary) != [], inspect(violation)
      end

      assert violations("Delivery reports have slowed or stopped", @internal_vocabulary) == []
    end

    test "the literal-gating detector accepts only a both-predicate conjunction" do
      assert literal_gated?(gated_source("absence_flowing?(a) and queued_none?(q)"))
      assert literal_gated?(gated_source("queued_none?(q) and absence_flowing?(a)"))

      refute literal_gated?(gated_source("true"))
      refute literal_gated?(gated_source("absence_flowing?(a)"))
      refute literal_gated?(gated_source("queued_none?(q)"))
      refute literal_gated?(gated_source("absence_flowing?(a) or queued_none?(q)"))
      refute literal_gated?(~s|def f, do: "#{@literal}"|)
      refute literal_gated?("def f, do: :ok")

      two = """
      def f(a, q) do
        cond do
          absence_flowing?(a) and queued_none?(q) -> "#{@literal}"
          true -> "#{@literal}"
        end
      end
      """

      refute literal_gated?(two)
    end

    test "the literal counter ignores comment lines and counts live ones" do
      assert literal_count("# #{@literal}\n  # #{@literal}\n") == 0
      assert literal_count(~s|x = "#{@literal}"\n# #{@literal}\ny = "#{@literal}"\n|) == 2
    end

    test "the reader-call detector accepts the guarded shapes and rejects the rest" do
      assert reader_violations(reader_source(~s|reader.(%{tenant_id: tenant_id}, [])|)) == []

      assert reader_violations(
               reader_source(~s|queue_reader.(%{tenant_id: tenant_id, sample_limit: 1})|)
             ) ==
               []

      assert :reader_arguments in reader_violations(
               reader_source(~s|reader.(%{tenant_id: [tenant_id]}, [])|)
             )

      assert :reader_arguments in reader_violations(
               reader_source(~s|reader.(%{tenant_id: tenant_id, other: 1}, [])|)
             )

      assert :reader_arguments in reader_violations(
               reader_source(~s|reader.(%{tenant_id: tenant_id}, [telemetry: true])|)
             )

      assert :reader_arguments in reader_violations(reader_source(~s|reader.(tenant_ids, [])|))

      assert :telemetry_option in reader_violations(
               reader_source(~s|reader.(%{tenant_id: tenant_id}, telemetry: true)|)
             )

      outside = """
      defmodule M do
        defp other(reader, tenant_id), do: reader.(%{tenant_id: tenant_id}, [])
      end
      """

      assert :reader_outside_helper in reader_violations(outside)

      enumerated = """
      defmodule M do
        defp run_absence_read(reader, ids), do: Enum.map(ids, fn id -> reader.(%{tenant_id: id}, []) end)
      end
      """

      assert :reader_enumerated in reader_violations(enumerated)

      ungated = """
      defmodule M do
        defp start(socket) do
          case socket.assigns.selected_tenant_id do
            tenant_id -> start_absence_legs(socket, tenant_id)
          end
        end
      end
      """

      assert :legs_not_binary_gated in reader_violations(ungated)
    end

    test "the reference counter counts call and capture forms and ignores sibling names" do
      source = """
      defmodule M do
        def a, do: DeliveryAbsence.verdict(%{}, [])
        def b, do: &DeliveryAbsence.verdict/2
        def c, do: DeliveryAbsence.verdict_defaults()
        def d, do: DeliveryAbsence.verdicts()
        def e, do: DeliveryAbsence.read_tenant(%{})
      end
      """

      assert reference_count(source, :verdict) == 2
      assert reference_count(source, :read_tenant) == 1
    end
  end

  # ---------------------------------------------------------------------------
  # The all-clear
  # ---------------------------------------------------------------------------

  describe "the all-clear is reachable only for a flowing verdict with a known-zero queue" do
    test "every verdict and reason crossed with the queued shapes" do
      queued_values = [
        @queued_zero,
        nil,
        %{count: 2, lookback_hours: 720},
        %{count: "0"}
      ]

      for absence <- all_absences(), queued <- queued_values do
        html = render_overview(absence, queued)
        earned? = match?(%{verdict: :confirmed_flowing}, absence) and queued == @queued_zero

        assert html =~ @literal == earned?,
               "all-clear #{inspect(earned?)} expected for #{inspect(absence)} with #{inspect(queued)}"

        cond do
          not match?(%{verdict: :confirmed_flowing}, absence) ->
            assert_clean(
              [visible_text(html)],
              @all_clear_claims,
              "non-flowing #{inspect(absence)}"
            )

            refute card_html(html) =~ "text-success"
            refute card_html(html) =~ "hero-check-circle"

          not earned? ->
            assert_clean([status_text(html)], @all_clear_claims, "withheld #{inspect(queued)}")
            refute status_html(html) =~ "text-success"

          true ->
            :ok
        end
      end
    end

    test "an unknown, missing or malformed verdict never earns it" do
      for absence <- [
            nil,
            :loading,
            %{verdict: :future_atom},
            :confirmed_flowing,
            %{reason: :x},
            "flowing"
          ] do
        refute render_overview(absence, @queued_zero) =~ @literal, inspect(absence)
      end
    end

    test "the literal is gated by both predicates and exists once" do
      assert literal_gated?(File.read!(@health_overview))

      total =
        @lib_root
        |> Path.join("**/*.{ex,heex}")
        |> Path.wildcard()
        |> Enum.map(&literal_count(File.read!(&1)))
        |> Enum.sum()

      assert total == 1
    end
  end

  # ---------------------------------------------------------------------------
  # Failure shapes
  # ---------------------------------------------------------------------------

  describe "every failure shape reads unavailable and never healthy" do
    setup do
      OperatorFixtures.clear_absence_reader!()
      on_exit(&OperatorFixtures.clear_absence_reader!/0)
      :ok
    end

    for {name, {_reader, _opts}} <- AbsenceLive.failure_readers() do
      test "a verdict read that #{name} renders the unavailable card", %{conn: conn} do
        {reader, opts} = Keyword.fetch!(AbsenceLive.failure_readers(), unquote(name))
        AbsenceLive.insert_delivery!(last_event_type: :delivered)

        OperatorFixtures.arm_absence_reader!(
          reader,
          [queue_reader: AbsenceLive.queue_result(0)] ++ opts
        )

        {:ok, view, _html} = open(conn)
        html = render_async(view)

        assert has_element?(view, @card, "Can't check right now")
        card = view |> element(@card) |> render()
        status = view |> element(@status) |> render()

        assert_clean(
          [visible_text(card), visible_text(status)],
          @all_clear_claims,
          "#{unquote(name)}"
        )

        refute card =~ "text-success"
        refute card =~ "hero-check-circle"
        refute html =~ "Delivery reports are arriving"
        refute html =~ @literal
      end
    end

    for {name, {_reader, _opts}} <- AbsenceLive.queue_failure_readers() do
      test "a queue read that #{name} beside a flowing verdict shows no all-clear", %{conn: conn} do
        {reader, opts} = Keyword.fetch!(AbsenceLive.queue_failure_readers(), unquote(name))
        AbsenceLive.insert_delivery!(last_event_type: :delivered)

        OperatorFixtures.arm_absence_reader!(
          AbsenceLive.flowing_verdict(),
          [queue_reader: reader] ++ opts
        )

        {:ok, view, _html} = open(conn)
        html = render_async(view)

        refute html =~ @literal
        status = view |> element(@status) |> render()
        assert_clean([visible_text(status)], @all_clear_claims, "queue #{unquote(name)}")
      end
    end

    test "the unavailable verdict is itself non-positive" do
      refute DeliveryAbsence.exit_code(:unavailable) == 0
    end
  end

  # ---------------------------------------------------------------------------
  # No cross-Account read
  # ---------------------------------------------------------------------------

  describe "no read crosses Accounts" do
    setup do
      OperatorFixtures.clear_absence_reader!()
      on_exit(&OperatorFixtures.clear_absence_reader!/0)
      :ok
    end

    test "the readers run only through the guarded helpers with one binary Account id" do
      assert reader_violations(File.read!(@operator_live)) == []
    end

    test "each read model function is referenced once in admin lib" do
      for fun <- [:verdict, :read_tenant] do
        total =
          @lib_root
          |> Path.join("**/*.ex")
          |> Path.wildcard()
          |> Enum.map(&reference_count(File.read!(&1), fun))
          |> Enum.sum()

        assert total == 1, "#{fun} referenced #{total} times"
      end
    end

    test "two Accounts and no tenant_id read nothing and ask for an Account", %{conn: conn} do
      AbsenceLive.insert_delivery!(tenant_id: "alpha-tenant", provider_message_id: "pm-alpha")
      AbsenceLive.insert_delivery!(tenant_id: "beta-tenant", provider_message_id: "pm-beta")

      OperatorFixtures.arm_absence_reader!(
        AbsenceLive.recording_reader(self(), AbsenceLive.flowing_verdict()),
        queue_reader: AbsenceLive.recording_queue_reader(self(), AbsenceLive.queue_result(0))
      )

      {:ok, view, html} = live(AbsenceLive.operator_conn(conn), "/ops/mail")
      html = html <> render_async(view)

      assert html =~ "Choose an Account"
      refute_receive {:absence_read, _, _}, 100
      refute_receive {:absence_queue_read, _}, 100
    end

    test "the selected Account is the only one read and its list excludes the other's rows", %{
      conn: conn
    } do
      hours_ago = fn h -> DateTime.add(DateTime.utc_now(), -h, :hour) end

      AbsenceLive.insert_delivery!(
        recipient: "mine@example.com",
        dispatched_at: hours_ago.(72),
        last_event_at: hours_ago.(72),
        last_event_type: :dispatched
      )

      AbsenceLive.insert_delivery!(
        tenant_id: "other-tenant",
        provider_message_id: "pm-other",
        recipient: "theirs@example.com",
        dispatched_at: hours_ago.(72),
        last_event_at: hours_ago.(72),
        last_event_type: :dispatched
      )

      stalled = %{
        verdict: :stalled,
        reason: :confirmations_stopped,
        evidence: %{unconfirmed: 4},
        as_of: DateTime.utc_now(),
        window: %{stall_lookback_hours: 168}
      }

      OperatorFixtures.arm_absence_reader!(
        AbsenceLive.recording_reader(self(), stalled),
        queue_reader: AbsenceLive.recording_queue_reader(self(), AbsenceLive.queue_result(0))
      )

      {:ok, view, _html} = open(conn)
      render_async(view)

      assert_received {:absence_read, %{tenant_id: "test-tenant"} = filters, []}
      assert filters == %{tenant_id: "test-tenant"}
      assert_received {:absence_queue_read, %{tenant_id: "test-tenant"}}
      refute_received {:absence_read, _, _}
      refute_received {:absence_queue_read, _}

      view
      |> element("[data-testid='operator-health-absence-link-awaiting-report']")
      |> render_click()

      html = render(view)
      assert html =~ "mine@example.com"
      refute html =~ "theirs@example.com"
    end
  end

  # ---------------------------------------------------------------------------
  # Copy and links
  # ---------------------------------------------------------------------------

  describe "the card copy" do
    test "no verdict, reason or loading state uses internal vocabulary" do
      links = [
        %{kind: :awaiting_report, path: "/ops/mail?view=deliveries", count: 3},
        %{kind: :not_handed_off, path: "/ops/mail?view=deliveries", count: 3}
      ]

      for absence <- all_absences() ++ [:loading] do
        html = render_overview(absence, @queued_zero, links)
        card = card_html(html)

        assert_clean([visible_text(card)], @internal_vocabulary, "card #{inspect(absence)}")

        heading =
          card |> Floki.parse_fragment!() |> Floki.find("h2") |> Floki.text() |> String.trim()

        assert heading != "", "heading must be visible text for #{inspect(absence)}"

        icons = card |> Floki.parse_fragment!() |> Floki.find("[class*='hero-']")
        assert icons != []
        assert Enum.all?(icons, &(Floki.attribute(&1, "aria-hidden") == ["true"]))
      end
    end
  end

  describe "the drill-in links" do
    test "an awaiting-report link renders only for stalled and unconfirmable" do
      links = [%{kind: :awaiting_report, path: "/ops/mail?view=deliveries", count: 5}]

      for absence <- all_absences() do
        html = render_overview(absence, @queued_zero, links)

        shown? =
          html
          |> Floki.parse_fragment!()
          |> Floki.find("[data-testid='operator-health-absence-link-awaiting-report']")
          |> Kernel.!=([])

        assert shown? == absence.verdict in [:stalled, :unconfirmable],
               "awaiting-report link wrong for #{inspect(absence.verdict)}"
      end
    end
  end

  # ---------------------------------------------------------------------------
  # Rendering helpers
  # ---------------------------------------------------------------------------

  defp open(conn) do
    live(
      AbsenceLive.operator_conn(conn),
      AbsenceLive.operator_path(%{"tenant_id" => AbsenceLive.tenant_id()})
    )
  end

  defp result(verdict, reason) do
    %{verdict: verdict, reason: reason, evidence: %{}, as_of: @checked_at, window: %{}}
  end

  defp all_absences do
    for verdict <- DeliveryAbsence.verdicts(),
        reason <- Map.fetch!(DeliveryAbsence.verdict_reasons(), verdict),
        do: result(verdict, reason)
  end

  defp ready_states do
    for key <- [:failed_ingest, :orphan_backlog, :delivery_activity, :inbound_activity],
        into: %{},
        do: {key, %{status: :ready, checked_at: @checked_at}}
  end

  defp render_overview(absence, queued, links \\ []) do
    render_component(&HealthOverview.overview/1,
      issues: [],
      activity: %{deliveries: %{total: 21}, inbound: %{total: 3}},
      states: ready_states(),
      deliveries_path: "/ops/mail?view=deliveries",
      inbound_path: "/ops/mail/inbound",
      window_copy: "Last 7 days",
      window_description: "Health looks at the last 7 days.",
      observed_at: @checked_at,
      absence: absence,
      absence_queued: queued,
      absence_links: links
    )
  end

  defp card_html(html),
    do: html |> Floki.parse_fragment!() |> Floki.find(@card) |> Floki.raw_html()

  defp status_html(html),
    do: html |> Floki.parse_fragment!() |> Floki.find(@status) |> Floki.raw_html()

  defp status_text(html), do: html |> status_html() |> visible_text()

  defp visible_text(html) do
    html
    |> Floki.parse_fragment!()
    |> Floki.filter_out("script")
    |> Floki.text(sep: " ")
    |> String.replace(~r/\s+/, " ")
  end

  defp violations(text, patterns), do: Enum.filter(patterns, &Regex.match?(&1, text))

  defp assert_clean(corpus, patterns, label) do
    for text <- corpus do
      hits = violations(text, patterns)

      assert hits == [],
             "#{label}: #{inspect(Enum.map(hits, &Regex.source/1))} matched #{inspect(text)}"
    end
  end

  # ---------------------------------------------------------------------------
  # Source detectors (pure functions over source strings)
  # ---------------------------------------------------------------------------

  defp gated_source(condition) do
    """
    def f(a, q) do
      cond do
        #{condition} -> "#{@literal}"
        true -> "other"
      end
    end
    """
  end

  # True only when the literal occurs at least once and every occurrence sits in
  # a `cond` clause whose condition is a conjunction of both predicates.
  defp literal_gated?(source) do
    ast = Code.string_to_quoted!(source)

    total = count_nodes(ast, &(&1 == @literal))

    gated =
      ast
      |> collect(fn
        {:cond, _, [[do: clauses]]} -> clauses
        _ -> nil
      end)
      |> List.flatten()
      |> Enum.filter(fn
        {:->, _, [[condition], body]} ->
          both_predicates?(condition) and count_nodes(body, &(&1 == @literal)) > 0

        _ ->
          false
      end)
      |> Enum.map(fn {:->, _, [_cond, body]} -> count_nodes(body, &(&1 == @literal)) end)
      |> Enum.sum()

    total >= 1 and gated == total
  end

  defp both_predicates?(condition) do
    names =
      condition
      |> conjuncts()
      |> Enum.flat_map(fn
        {name, _, args} when is_atom(name) and is_list(args) -> [name]
        _ -> []
      end)

    :absence_flowing? in names and :queued_none? in names
  end

  defp conjuncts({op, _, [left, right]}) when op in [:and, :&&],
    do: conjuncts(left) ++ conjuncts(right)

  defp conjuncts(other), do: [other]

  defp literal_count(source) do
    source
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(String.trim_leading(&1), "#"))
    |> Enum.map(&length(:binary.matches(&1, @literal)))
    |> Enum.sum()
  end

  defp reader_source(call) do
    name =
      if String.starts_with?(call, "queue_reader"),
        do: "run_queued_read",
        else: "run_absence_read"

    """
    defmodule M do
      defp #{name}(reader, queue_reader, tenant_id), do: #{call}

      defp start(socket) do
        case socket.assigns.selected_tenant_id do
          tenant_id when is_binary(tenant_id) -> start_absence_legs(socket, tenant_id)
        end
      end
    end
    """
  end

  @helper_defs [:run_absence_read, :run_queued_read]

  defp reader_violations(source) do
    ast = Code.string_to_quoted!(source)

    defs =
      collect(ast, fn
        {kind, _, [head, [do: body]]} when kind in [:def, :defp] -> {def_name(head), body}
        _ -> nil
      end)

    calls =
      for {name, body} <- defs,
          call <- collect(body, &reader_call/1),
          do: {name, call}

    arg_violations =
      for {_name, {reader, args}} <- calls,
          not valid_reader_args?(reader, args),
          do: :reader_arguments

    outside =
      for {name, _call} <- calls, name not in @helper_defs, do: :reader_outside_helper

    enumerated =
      for {_name, body} <- defs,
          enum <- collect(body, &enumeration/1),
          count_nodes(enum, &reader_call?/1) > 0,
          do: :reader_enumerated

    telemetry = if count_nodes(ast, &telemetry_pair?/1) > 0, do: [:telemetry_option], else: []

    legs = legs_violations(Enum.map(defs, &elem(&1, 1)))

    Enum.uniq(arg_violations ++ outside ++ enumerated ++ telemetry ++ legs)
  end

  defp def_name({:when, _, [head | _]}), do: def_name(head)
  defp def_name({name, _, _}), do: name

  defp reader_call({{:., _, [{name, _, ctx}]}, _, args})
       when name in [:reader, :queue_reader] and is_atom(ctx),
       do: {name, args}

  defp reader_call(_node), do: nil

  defp reader_call?(node), do: reader_call(node) != nil

  defp telemetry_pair?({:telemetry, _value}), do: true
  defp telemetry_pair?(_node), do: false

  defp enumeration({{:., _, [{:__aliases__, _, [:Enum]}, _fun]}, _, _} = node), do: node
  defp enumeration({:for, _, _} = node), do: node
  defp enumeration(_node), do: nil

  defp valid_reader_args?(:reader, [map, []]), do: valid_reader_map?(map, [:tenant_id])

  defp valid_reader_args?(:queue_reader, [map]),
    do: valid_reader_map?(map, [:tenant_id, :sample_limit])

  defp valid_reader_args?(_reader, _args), do: false

  defp valid_reader_map?({:%{}, _, pairs}, allowed) do
    keys = Keyword.keys(pairs)

    :tenant_id in keys and Enum.all?(keys, &(&1 in allowed)) and
      match?({:tenant_id, _, ctx} when is_atom(ctx), Keyword.fetch!(pairs, :tenant_id))
  end

  defp valid_reader_map?(_other, _allowed), do: false

  # `start_absence_legs` may only be called from a case clause guarded by
  # `is_binary(tenant_id)`.
  defp legs_violations(bodies) do
    total = bodies |> Enum.map(&count_nodes(&1, fn n -> legs_call?(n) end)) |> Enum.sum()
    gated = bodies |> Enum.map(&gated_legs/1) |> Enum.sum()

    if total == gated, do: [], else: [:legs_not_binary_gated]
  end

  defp gated_legs(body) do
    body
    |> collect(fn
      {:->, _, [[{:when, _, [_pattern, guard]}], clause_body]} ->
        if count_nodes(guard, fn n -> binary_guard?(n) end) > 0,
          do: count_nodes(clause_body, fn n -> legs_call?(n) end),
          else: 0

      _ ->
        nil
    end)
    |> Enum.sum()
  end

  defp legs_call?({:start_absence_legs, _, args}) when is_list(args), do: true
  defp legs_call?(_node), do: false

  defp binary_guard?({:is_binary, _, [{:tenant_id, _, ctx}]}) when is_atom(ctx), do: true
  defp binary_guard?(_node), do: false

  defp reference_count(source, fun) do
    source
    |> Code.string_to_quoted!()
    |> count_nodes(fn
      {:., _, [{:__aliases__, _, aliases}, ^fun]} -> List.last(aliases) == :DeliveryAbsence
      _ -> false
    end)
  end

  # Applies `fun` to every node; collects the non-nil results.
  defp collect(ast, fun) do
    {_ast, acc} =
      Macro.prewalk(ast, [], fn node, acc ->
        case fun.(node) do
          nil -> {node, acc}
          value -> {node, [value | acc]}
        end
      end)

    Enum.reverse(acc)
  end

  defp count_nodes(ast, predicate) do
    {_ast, count} =
      Macro.prewalk(ast, 0, fn node, count ->
        if predicate.(node), do: {node, count + 1}, else: {node, count}
      end)

    count
  end
end
