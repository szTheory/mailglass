defmodule Mailglass.Operator.DeliveryAbsenceTelemetryPiiTest do
  use Mailglass.DataCase, async: true

  import Ecto.Query

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.Outbound.Delivery
  alias Mailglass.TestRepo
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @event [:mailglass, :delivery, :absence, :stop]

  # The documented key sets for this event.
  @metadata_whitelist [:tenant_id, :verdict, :reason]
  @measurement_keys [
    :dispatched_unconfirmed_count,
    :duration,
    :oldest_unconfirmed_age_seconds,
    :stuck_queued_count,
    :zero_days_now
  ]

  setup do
    unique = System.unique_integer([:positive])
    tenant = "tenant-pii-#{unique}"
    handler_id = "absence-pii-#{unique}"
    test_pid = self()

    :telemetry.attach(
      handler_id,
      @event,
      fn _event, measurements, metadata, _config ->
        send(test_pid, {:absence_event, measurements, metadata})
      end,
      nil
    )

    on_exit(fn -> :telemetry.detach(handler_id) end)

    sentinels = %{
      recipient: "sentinel-rcpt-#{unique}@pii.example",
      subject: "SENTINEL-SUBJECT-#{unique}",
      header: "X-SENTINEL-HEADER-#{unique}",
      mailable: "Sentinel.Mailable#{unique}"
    }

    {:ok, tenant: tenant, sentinels: sentinels}
  end

  # Private pure scanners, with teeth tests below.

  defp leaks(term, sentinels), do: term |> flatten() |> Enum.filter(&contains_any?(&1, sentinels))

  defp flatten(%{__struct__: _} = struct), do: struct |> Map.from_struct() |> flatten()

  defp flatten(map) when is_map(map),
    do: Enum.flat_map(map, fn {k, v} -> flatten(k) ++ flatten(v) end)

  defp flatten(list) when is_list(list), do: Enum.flat_map(list, &flatten/1)
  defp flatten(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> flatten()
  defp flatten(atom) when is_atom(atom), do: [Atom.to_string(atom)]
  defp flatten(binary) when is_binary(binary), do: [binary]
  defp flatten(other), do: [inspect(other)]

  defp contains_any?(text, sentinels), do: Enum.any?(sentinels, &String.contains?(text, &1))

  defp unexpected_keys(metadata, whitelist), do: Map.keys(metadata) -- whitelist

  defp seed!(tenant, s) do
    AbsenceFixtures.daily_traffic!(tenant, @as_of, for(d <- 0..13, do: {d, 6, :confirmed}))

    at = DateTime.add(@as_of, -50 * 3600, :second)
    queued_at = DateTime.add(@as_of, -3 * 3600, :second)

    unconfirmed =
      AbsenceFixtures.insert_delivery!(%{
        tenant_id: tenant,
        recipient: s.recipient,
        mailable: s.mailable,
        dispatched_at: at,
        last_event_at: at,
        metadata: %{"subject" => s.subject, "headers" => %{s.header => s.header}}
      })

    queued =
      AbsenceFixtures.insert_delivery!(%{
        tenant_id: tenant,
        recipient: s.recipient,
        mailable: s.mailable,
        status: :queued,
        last_event_type: :queued,
        inserted_at: queued_at,
        last_event_at: queued_at,
        metadata: %{"subject" => s.subject, "headers" => %{s.header => s.header}}
      })

    {unconfirmed, queued}
  end

  defp payload(tenant) do
    assert_receive {:absence_event, measurements, %{tenant_id: ^tenant} = metadata}, 1_000
    {measurements, metadata}
  end

  describe "sentinel recipient" do
    test "no sentinel appears anywhere in the emitted event", %{tenant: tenant, sentinels: s} do
      seed!(tenant, s)

      result = DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of}, telemetry: true)
      {measurements, metadata} = payload(tenant)

      all = Map.values(s)
      assert leaks(measurements, all) == []
      assert leaks(metadata, all) == []
      refute contains_any?(inspect({measurements, metadata}, limit: :infinity), all)

      # The verdict read the seeded rows, so a clean scan is not vacuous.
      assert measurements.dispatched_unconfirmed_count >= 1
      assert measurements.stuck_queued_count >= 1
      assert result.verdict in DeliveryAbsence.verdicts()
    end

    test "the metadata keys are exactly the whitelist and the measurement keys the documented five",
         %{tenant: tenant, sentinels: s} do
      seed!(tenant, s)
      DeliveryAbsence.verdict(%{tenant_id: tenant, as_of: @as_of}, telemetry: true)
      {measurements, metadata} = payload(tenant)

      assert Enum.sort(Map.keys(metadata)) == Enum.sort(@metadata_whitelist)
      assert unexpected_keys(metadata, @metadata_whitelist) == []
      assert Enum.sort(Map.keys(measurements)) == @measurement_keys
    end

    test "the database rows the verdict reads really hold every sentinel", %{
      tenant: tenant,
      sentinels: s
    } do
      {unconfirmed, queued} = seed!(tenant, s)

      rows = TestRepo.all(from(d in Delivery, where: d.id in ^[unconfirmed.id, queued.id]))
      assert length(rows) == 2

      for row <- rows do
        assert row.recipient == s.recipient
        assert row.mailable == s.mailable
        assert row.metadata["subject"] == s.subject
        assert row.metadata["headers"] == %{s.header => s.header}
      end
    end
  end

  describe "scanner teeth" do
    @sentinels ["SENT-1", "SENT-2"]

    test "passes a clean payload" do
      clean = %{tenant_id: "t", verdict: :silent, reason: :zero_days_exceed_envelope}
      assert leaks(clean, @sentinels) == []
      assert unexpected_keys(clean, @metadata_whitelist) == []
    end

    test "flags a sentinel as a value, a key and inside nesting" do
      assert leaks(%{tenant_id: "x-SENT-1-y"}, @sentinels) != []
      assert leaks(%{"SENT-2" => 1}, @sentinels) != []

      assert leaks(%{a: [1, {:ok, %{deep: [%{__struct__: Foo, field: "SENT-1"}]}}]}, @sentinels) !=
               []

      assert leaks(%{reason: :"has-SENT-1"}, @sentinels) != []
    end

    test "flags a recipient key and any other unexpected key" do
      planted = %{tenant_id: "t", verdict: :silent, reason: :x, recipient: "x"}
      assert unexpected_keys(planted, @metadata_whitelist) == [:recipient]

      assert Enum.sort(unexpected_keys(Map.put(planted, :foo, 1), @metadata_whitelist)) ==
               [:foo, :recipient]
    end
  end
end
