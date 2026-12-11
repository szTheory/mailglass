defmodule Mailglass.Operator.DeliveryAbsenceTest do
  use Mailglass.DataCase, async: true

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]

  describe "tracer: GetFluent-shape fixture" do
    test "counts only rows inside the 168h lookback and past the 24h cutoff" do
      rows = AbsenceFixtures.getfluent_shape!("tenant-a", @as_of)

      lookback_start = DateTime.add(@as_of, -168 * 3600, :second)
      cutoff = DateTime.add(@as_of, -24 * 3600, :second)

      expected =
        Enum.filter(rows, fn row ->
          DateTime.compare(row.dispatched_at, lookback_start) != :lt and
            DateTime.compare(row.dispatched_at, cutoff) != :gt
        end)

      assert Enum.any?(rows, &(DateTime.compare(&1.dispatched_at, lookback_start) == :lt))
      assert expected != []
      assert length(expected) < length(rows)

      result = DeliveryAbsence.read_tenant(%{tenant_id: "tenant-a", as_of: @as_of})

      assert result.dispatched_unconfirmed.count == length(expected)

      assert result.dispatched_unconfirmed.oldest_dispatched_at ==
               expected |> Enum.map(& &1.dispatched_at) |> Enum.min(DateTime)

      assert MapSet.subset?(
               MapSet.new(result.dispatched_unconfirmed.sample_ids),
               MapSet.new(expected, & &1.id)
             )

      assert Enum.sort(Map.keys(result)) ==
               [:as_of, :dispatched_unconfirmed, :stuck_queued, :tenant_id, :window]

      assert Enum.sort(Map.keys(result.window)) ==
               [:lookback_hours, :queued_lookback_hours, :unconfirmed_after_hours]

      assert result.window == %{
               lookback_hours: 168,
               unconfirmed_after_hours: 24,
               queued_lookback_hours: 720
             }
    end
  end

  defp hours_ago(hours), do: DateTime.add(@as_of, -hours * 3600, :second)
  defp seconds_ago(seconds), do: DateTime.add(@as_of, -seconds, :second)

  defp stalled!(tenant, dispatched_at, extra \\ %{}) do
    AbsenceFixtures.insert_delivery!(
      Map.merge(
        %{tenant_id: tenant, dispatched_at: dispatched_at, last_event_at: dispatched_at},
        extra
      )
    )
  end

  defp queued!(tenant, inserted_at) do
    AbsenceFixtures.insert_delivery!(%{
      tenant_id: tenant,
      status: :queued,
      last_event_type: :queued,
      inserted_at: inserted_at,
      last_event_at: inserted_at
    })
  end

  defp read(opts \\ []) do
    DeliveryAbsence.read_tenant(Map.merge(%{tenant_id: "tenant-a", as_of: @as_of}, Map.new(opts)))
  end

  describe "stuck :queued finding" do
    test "15 minute boundary is inclusive" do
      queued!("tenant-a", seconds_ago(15 * 60))
      queued!("tenant-a", seconds_ago(14 * 60))
      assert read().stuck_queued.count == 1
    end

    test "reports count, oldest inserted_at and sample ids, never summed with dispatched" do
      old = queued!("tenant-a", hours_ago(3))
      queued!("tenant-a", hours_ago(2))
      for h <- [30, 40, 50], do: stalled!("tenant-a", hours_ago(h))

      result = read()
      assert result.stuck_queued.count == 2
      assert result.dispatched_unconfirmed.count == 3
      assert result.stuck_queued.oldest_inserted_at == old.inserted_at
      assert old.id in result.stuck_queued.sample_ids
    end

    test "non-queued rows never appear and own 720h window applies" do
      stalled!("tenant-a", hours_ago(30))
      ten_days = queued!("tenant-a", hours_ago(240))
      edge = queued!("tenant-a", hours_ago(720))
      queued!("tenant-a", DateTime.add(hours_ago(720), -1, :second))

      result = read()
      assert result.stuck_queued.count == 2
      assert MapSet.new(result.stuck_queued.sample_ids) == MapSet.new([ten_days.id, edge.id])

      assert read(queued_lookback_hours: 24).stuck_queued.count == 0
    end
  end

  describe "option handling" do
    test "lookback_hours above 168 is clamped" do
      stalled!("tenant-a", hours_ago(200))
      stalled!("tenant-a", hours_ago(100))

      big = read(lookback_hours: 10_000)
      assert big.window.lookback_hours == 168
      assert big.dispatched_unconfirmed.count == 1
      assert big.dispatched_unconfirmed.count == read().dispatched_unconfirmed.count
    end

    test "queued_lookback_hours above 720 is clamped; default is 720" do
      queued!("tenant-a", hours_ago(720))
      queued!("tenant-a", hours_ago(800))

      assert read().window.queued_lookback_hours == 720
      result = read(queued_lookback_hours: 10_000)
      assert result.window.queued_lookback_hours == 720
      assert result.stuck_queued.count == 1
    end

    test "invalid values fall back to defaults" do
      for key <- [:lookback_hours, :queued_lookback_hours, :unconfirmed_after_hours],
          bad <- [0, -5, "12", 1.5, nil] do
        assert read([{key, bad}]).window ==
                 %{lookback_hours: 168, unconfirmed_after_hours: 24, queued_lookback_hours: 720}
      end
    end

    test "sample_ids are capped by default, by option, and by the hard cap" do
      for i <- 1..25, do: stalled!("tenant-a", hours_ago(30 + i))

      result = read()
      assert result.dispatched_unconfirmed.count == 25
      assert length(result.dispatched_unconfirmed.sample_ids) == 20
      assert length(read(sample_limit: 5).dispatched_unconfirmed.sample_ids) == 5
      assert length(read(sample_limit: 10_000).dispatched_unconfirmed.sample_ids) == 25
    end

    test "dispatched boundary is inclusive and unconfirmed_after_hours moves the cutoff" do
      stalled!("tenant-a", hours_ago(24))
      stalled!("tenant-a", seconds_ago(24 * 3600 - 1))
      assert read().dispatched_unconfirmed.count == 1
      assert read(unconfirmed_after_hours: 48).dispatched_unconfirmed.count == 0
    end

    test "deferred is a candidate; opened and clicked are not" do
      stalled!("tenant-a", hours_ago(30), %{last_event_type: :deferred})
      stalled!("tenant-a", hours_ago(30), %{last_event_type: :opened})
      stalled!("tenant-a", hours_ago(30), %{last_event_type: :clicked})
      assert read().dispatched_unconfirmed.count == 1
    end
  end

  describe "tenant and clock handling" do
    test "nil, blank or missing tenant_id raises ArgumentError" do
      for filters <- [%{tenant_id: nil}, %{tenant_id: ""}, %{}] do
        assert_raise ArgumentError, fn -> DeliveryAbsence.read_tenant(filters) end
      end
    end

    test "other tenants never leak and keyword filters work" do
      stalled!("tenant-b", hours_ago(30))
      stalled!("tenant-a", hours_ago(30))

      result = DeliveryAbsence.read_tenant(tenant_id: "tenant-a", as_of: @as_of)
      assert result.dispatched_unconfirmed.count == 1
    end

    test "omitting as_of uses the Clock" do
      Mailglass.Clock.Frozen.freeze(@as_of)
      on_exit(&Mailglass.Clock.Frozen.unfreeze/0)
      stalled!("tenant-a", hours_ago(30))

      result = DeliveryAbsence.read_tenant(%{tenant_id: "tenant-a"})
      assert result.as_of == @as_of
      assert result.dispatched_unconfirmed.count == 1
    end
  end

  describe "explain_queries/1" do
    test "returns four unexecuted Ecto queries" do
      queries = DeliveryAbsence.explain_queries(%{tenant_id: "tenant-a", as_of: @as_of})

      assert Enum.sort(Map.keys(queries)) ==
               [
                 :dispatched_unconfirmed_count,
                 :dispatched_unconfirmed_sample,
                 :stuck_queued_count,
                 :stuck_queued_sample
               ]

      assert Enum.all?(Map.values(queries), &match?(%Ecto.Query{}, &1))
    end
  end

  describe "oracle matrix" do
    @excluded [:bounced, :rejected, :complained, :unsubscribed, :failed, :opened, :clicked]

    # Written from the requirement sentence, not from the query: a candidate is
    # sent or dispatched, has a dispatched instant, is unconfirmed, not terminal,
    # and has no negative or engagement last event.
    defp oracle?({status, last_event_type, terminal, delivered?, dispatched?}) do
      status in [:sent, :dispatched] and dispatched? and not delivered? and not terminal and
        last_event_type not in @excluded
    end

    defp matrix do
      for status <- Ecto.Enum.values(Mailglass.Outbound.Delivery, :status),
          last_event_type <- Ecto.Enum.values(Mailglass.Outbound.Delivery, :last_event_type),
          terminal <- [true, false],
          delivered? <- [true, false],
          dispatched? <- [true, false] do
        {status, last_event_type, terminal, delivered?, dispatched?}
      end
    end

    defp seed_matrix!(tenant) do
      stalled_at = hours_ago(48)

      for {status, last_event_type, terminal, delivered?, dispatched?} = combo <- matrix() do
        row =
          AbsenceFixtures.insert_delivery!(%{
            tenant_id: tenant,
            status: status,
            last_event_type: last_event_type,
            terminal: terminal,
            delivered_at: if(delivered?, do: hours_ago(40)),
            dispatched_at: if(dispatched?, do: stalled_at),
            last_event_at: stalled_at
          })

        {combo, row.id}
      end
    end

    test "candidate set equals the oracle across the whole state space" do
      seeded = seed_matrix!("tenant-a")
      oracle_ids = for {combo, id} <- seeded, oracle?(combo), into: MapSet.new(), do: id

      assert MapSet.size(oracle_ids) > 0
      assert MapSet.size(oracle_ids) < length(seeded)
      assert MapSet.size(oracle_ids) < 100

      deferred_ids =
        for {{status, :deferred, _, _, _} = combo, id} <- seeded,
            status in [:sent, :dispatched],
            oracle?(combo),
            do: id

      assert deferred_ids != []
      assert MapSet.subset?(MapSet.new(deferred_ids), oracle_ids)

      result = read(sample_limit: 100)
      assert result.dispatched_unconfirmed.count == MapSet.size(oracle_ids)
      assert MapSet.new(result.dispatched_unconfirmed.sample_ids) == oracle_ids
    end

    test "a second tenant's identical matrix leaves the first tenant's result unchanged" do
      seed_matrix!("tenant-a")
      before = read(sample_limit: 100)

      seed_matrix!("tenant-b")
      assert read(sample_limit: 100) == before
    end
  end
end
