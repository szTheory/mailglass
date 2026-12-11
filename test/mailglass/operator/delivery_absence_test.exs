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
end
