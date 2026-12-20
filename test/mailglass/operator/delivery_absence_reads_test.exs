defmodule Mailglass.Operator.DeliveryAbsenceReadsTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  defp hours_ago(hours), do: DateTime.add(@as_of, -hours * 3600, :second)
  defp seconds_ago(seconds), do: DateTime.add(@as_of, -seconds, :second)

  defp filters(tenant, extra \\ []),
    do: Map.merge(%{tenant_id: tenant, as_of: @as_of}, Map.new(extra))

  defp seed!(tenant, specs), do: AbsenceFixtures.insert_many!(tenant, specs)

  # Candidate count from the dedicated read and from the Phase 186 read model.
  defp counts(tenant, extra \\ []) do
    f = filters(tenant, extra)

    {DeliveryAbsence.read_unconfirmed_count(f),
     DeliveryAbsence.read_tenant(f).dispatched_unconfirmed.count}
  end

  describe "deferral option" do
    setup do
      seed!("tenant-d", [
        %{dispatched_at: hours_ago(30), last_event_type: :deferred},
        %{dispatched_at: hours_ago(72), last_event_type: :deferred},
        %{dispatched_at: hours_ago(80), last_event_type: :deferred},
        %{dispatched_at: hours_ago(30)},
        # excluded: too young, confirmed, terminal-style failure, other tenant
        %{dispatched_at: hours_ago(10)},
        %{dispatched_at: hours_ago(30), confirmed: true}
      ])

      AbsenceFixtures.insert_delivery!(%{
        tenant_id: "tenant-d",
        dispatched_at: hours_ago(40),
        last_event_at: hours_ago(40),
        terminal: true
      })

      seed!("tenant-other", [%{dispatched_at: hours_ago(80), last_event_type: :deferred}])
      :ok
    end

    test "without the option a deferred row counts like any other (Phase 186 behaviour)" do
      assert {4, 4} = counts("tenant-d")
    end

    test "deferred rows are candidates only from the deferral horizon, inclusive" do
      # 30h deferred is out; 72h exactly and 80h are in; the 30h non-deferred row stays in.
      assert {3, 3} = counts("tenant-d", deferred_after_hours: 72)
    end

    test "a deferral horizon below the unconfirmed cutoff behaves as the cutoff" do
      seed!("tenant-low", [
        %{dispatched_at: hours_ago(23), last_event_type: :deferred},
        %{dispatched_at: hours_ago(25), last_event_type: :deferred},
        %{dispatched_at: hours_ago(2), last_event_type: :deferred}
      ])

      assert {1, 1} = counts("tenant-low", deferred_after_hours: 10)
    end

    test "the result window stays the three Phase 186 keys when the option is passed" do
      result = DeliveryAbsence.read_tenant(filters("tenant-d", deferred_after_hours: 72))

      assert result.window == %{
               lookback_hours: 168,
               unconfirmed_after_hours: 24,
               queued_lookback_hours: 720
             }
    end

    test "an invalid option is ignored" do
      assert {4, 4} = counts("tenant-d", deferred_after_hours: -3)
      assert {4, 4} = counts("tenant-d", deferred_after_hours: "72")
    end
  end

  describe "read_judged_dispatches/1" do
    test "counts confirmed and unconfirmed dispatches old enough to judge" do
      seed!("tenant-j", [
        %{dispatched_at: hours_ago(30)},
        %{dispatched_at: hours_ago(30), confirmed: true},
        %{dispatched_at: hours_ago(50), last_event_type: :deferred},
        # excluded: younger than 24h, older than the lookback
        %{dispatched_at: hours_ago(10)},
        %{dispatched_at: hours_ago(200)}
      ])

      AbsenceFixtures.insert_delivery!(%{
        tenant_id: "tenant-j",
        status: :queued,
        last_event_type: :queued,
        inserted_at: hours_ago(40),
        last_event_at: hours_ago(40)
      })

      seed!("tenant-j-other", [%{dispatched_at: hours_ago(30)}])

      assert DeliveryAbsence.read_judged_dispatches(filters("tenant-j")) == 3

      # deferred rows still inside the horizon are not judged
      assert DeliveryAbsence.read_judged_dispatches(filters("tenant-j", deferred_after_hours: 72)) ==
               2

      {candidates, _} = counts("tenant-j", deferred_after_hours: 72)

      assert DeliveryAbsence.read_judged_dispatches(filters("tenant-j", deferred_after_hours: 72)) >=
               candidates

      assert candidates == 1
    end
  end

  describe "confirmation_observed?/2" do
    test "true for a delivered row inside the horizon; the boundary instant counts" do
      # delivered_at = dispatched_at + 5s
      seed!("tenant-c1", [%{dispatched_at: seconds_ago(72 * 3600 + 5), confirmed: true}])
      seed!("tenant-c2", [%{dispatched_at: seconds_ago(72 * 3600 + 6), confirmed: true}])

      assert DeliveryAbsence.confirmation_observed?(filters("tenant-c1"), 72)
      refute DeliveryAbsence.confirmation_observed?(filters("tenant-c2"), 72)
    end

    test "rows without delivered_at never count, however many" do
      seed!("tenant-c3", for(h <- 1..500, do: %{dispatched_at: seconds_ago(h * 60)}))
      refute DeliveryAbsence.confirmation_observed?(filters("tenant-c3"), 720)
    end

    test "another tenant's delivered row never counts" do
      seed!("tenant-c4-other", [%{dispatched_at: hours_ago(2), confirmed: true}])
      seed!("tenant-c4", [%{dispatched_at: hours_ago(2)}])

      refute DeliveryAbsence.confirmation_observed?(filters("tenant-c4"), 720)
      assert DeliveryAbsence.confirmation_observed?(filters("tenant-c4-other"), 720)
    end

    test "the horizon is clamped to 720 hours" do
      seed!("tenant-c5", [%{dispatched_at: seconds_ago(719 * 3600 + 5), confirmed: true}])
      seed!("tenant-c6", [%{dispatched_at: seconds_ago(721 * 3600 + 5), confirmed: true}])

      assert DeliveryAbsence.confirmation_observed?(filters("tenant-c5"), 10_000)
      refute DeliveryAbsence.confirmation_observed?(filters("tenant-c6"), 10_000)
    end

    test "a non-positive horizon falls back to the default instead of raising" do
      seed!("tenant-c7", [%{dispatched_at: hours_ago(100), confirmed: true}])
      seed!("tenant-c7-old", [%{dispatched_at: hours_ago(800), confirmed: true}])

      for bad <- [0, -5, nil, "72"] do
        assert DeliveryAbsence.confirmation_observed?(filters("tenant-c7"), bad)
        refute DeliveryAbsence.confirmation_observed?(filters("tenant-c7-old"), bad)
      end
    end
  end

  describe "read_dispatch_baseline/1" do
    test "buckets by UTC calendar day, ascending, with correct counts" do
      seed!("tenant-b1", [
        %{dispatched_at: ~U[2026-06-10 23:59:59.999999Z]},
        %{dispatched_at: ~U[2026-06-10 12:00:00.000000Z]},
        %{dispatched_at: ~U[2026-06-11 00:00:00.000000Z]},
        %{dispatched_at: ~U[2026-06-15 09:00:00.000000Z], confirmed: true}
      ])

      AbsenceFixtures.insert_delivery!(%{
        tenant_id: "tenant-b1",
        status: :queued,
        last_event_type: :queued,
        inserted_at: ~U[2026-06-12 08:00:00.000000Z],
        last_event_at: ~U[2026-06-12 08:00:00.000000Z]
      })

      seed!("tenant-b1-other", [%{dispatched_at: ~U[2026-06-12 08:00:00.000000Z]}])

      baseline = DeliveryAbsence.read_dispatch_baseline(filters("tenant-b1"))

      assert baseline.days == [
               {~D[2026-06-10], 2},
               {~D[2026-06-11], 1},
               {~D[2026-06-15], 1}
             ]

      assert baseline.today == ~D[2026-06-15]
      assert baseline.window_start == ~D[2026-04-17]
    end

    test "returns at most 60 days, none older than today minus 59, and includes today" do
      plan = for d <- 0..89, do: {d, 2, :unconfirmed}
      AbsenceFixtures.daily_traffic!("tenant-b2", @as_of, plan)

      %{days: days, window_start: window_start} =
        DeliveryAbsence.read_dispatch_baseline(filters("tenant-b2"))

      assert length(days) == 60
      assert {~D[2026-06-15], 2} in days

      assert Enum.all?(days, fn {day, count} ->
               count == 2 and Date.compare(day, window_start) != :lt
             end)

      assert days |> List.first() |> elem(0) == ~D[2026-04-17]
    end

    test "the window edge is inclusive at the start and exclusive just before it" do
      seed!("tenant-b3", [
        %{dispatched_at: ~U[2026-04-17 00:00:00.000000Z]},
        %{dispatched_at: ~U[2026-04-16 23:59:59.999999Z]},
        # after as_of is excluded
        %{dispatched_at: ~U[2026-06-15 12:00:00.000001Z]}
      ])

      assert DeliveryAbsence.read_dispatch_baseline(filters("tenant-b3")).days ==
               [{~D[2026-04-17], 1}]
    end

    test "an empty tenant returns an empty days list" do
      assert %{days: []} = DeliveryAbsence.read_dispatch_baseline(filters("tenant-b4"))
    end
  end

  describe "read_recent_dispatches/1" do
    test "short and long counts have inclusive boundaries" do
      seed!("tenant-r", [
        %{dispatched_at: hours_ago(1)},
        %{dispatched_at: hours_ago(24)},
        %{dispatched_at: seconds_ago(24 * 3600 + 1)},
        %{dispatched_at: hours_ago(72)},
        # excluded: older than the long window, after as_of
        %{dispatched_at: seconds_ago(72 * 3600 + 1)},
        %{dispatched_at: DateTime.add(@as_of, 3600, :second)}
      ])

      seed!("tenant-r-other", [%{dispatched_at: hours_ago(1)}])

      assert DeliveryAbsence.read_recent_dispatches(filters("tenant-r")) == %{short: 2, long: 4}
    end

    test "custom short and long hours are honoured" do
      seed!("tenant-r2", [%{dispatched_at: hours_ago(5)}, %{dispatched_at: hours_ago(50)}])

      assert DeliveryAbsence.read_recent_dispatches(
               filters("tenant-r2", short_hours: 6, long_hours: 100)
             ) == %{short: 1, long: 2}
    end

    test "an empty tenant reads zeros" do
      assert DeliveryAbsence.read_recent_dispatches(filters("tenant-r3")) == %{short: 0, long: 0}
    end
  end

  describe "tenant isolation across the new reads" do
    defp all_reads(tenant) do
      f = filters(tenant)

      %{
        unconfirmed: DeliveryAbsence.read_unconfirmed_count(f),
        judged: DeliveryAbsence.read_judged_dispatches(f),
        horizon: DeliveryAbsence.confirmation_observed?(f, 720),
        recent_probe: DeliveryAbsence.confirmation_observed?(f, 72),
        baseline: DeliveryAbsence.read_dispatch_baseline(f),
        recent: DeliveryAbsence.read_recent_dispatches(f)
      }
    end

    test "tenant B sees none of tenant A's data and A is unchanged by B" do
      seed!("tenant-iso-a", [
        %{dispatched_at: hours_ago(30)},
        %{dispatched_at: hours_ago(40)},
        %{dispatched_at: hours_ago(3), confirmed: true}
      ])

      before_a = all_reads("tenant-iso-a")
      assert before_a.unconfirmed == 2
      assert before_a.horizon
      assert before_a.baseline.days != []

      b = all_reads("tenant-iso-b")
      assert b.unconfirmed == 0
      assert b.judged == 0
      refute b.horizon
      refute b.recent_probe
      assert b.baseline.days == []
      assert b.recent == %{short: 0, long: 0}

      seed!("tenant-iso-b", [
        %{dispatched_at: hours_ago(30)},
        %{dispatched_at: hours_ago(2), confirmed: true}
      ])

      assert all_reads("tenant-iso-a") == before_a
      assert all_reads("tenant-iso-b").unconfirmed == 1
    end
  end

  describe "explain_verdict_queries/1" do
    test "returns exactly the six production queries without executing them" do
      queries = DeliveryAbsence.explain_verdict_queries(filters("tenant-x"))

      assert queries |> Map.keys() |> Enum.sort() == [
               :confirmation_probe_horizon,
               :confirmation_probe_recent,
               :dispatch_baseline,
               :judged_dispatches,
               :recent_dispatches,
               :unconfirmed_count
             ]

      assert Enum.all?(Map.values(queries), &match?(%Ecto.Query{}, &1))
    end

    test "the Phase 186 explain set is unchanged" do
      assert filters("tenant-x") |> DeliveryAbsence.explain_queries() |> Map.keys() |> Enum.sort() ==
               [
                 :dispatched_unconfirmed_count,
                 :dispatched_unconfirmed_sample,
                 :stuck_queued_count,
                 :stuck_queued_sample
               ]
    end
  end
end
