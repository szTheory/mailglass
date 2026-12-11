defmodule Mailglass.Operator.DeliveryAbsenceContractTest do
  use Mailglass.DataCase, async: true

  import Ecto.Query

  alias Mailglass.Events.Event
  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.Outbound.Delivery
  alias Mailglass.TestRepo
  alias Mailglass.TestSupport.AbsenceFixtures

  @as_of ~U[2026-06-15 12:00:00.000000Z]
  @source Path.expand("../../../lib/mailglass/operator/delivery_absence.ex", __DIR__)

  @repo_writes ~w(insert insert! insert_all update update! update_all delete delete! delete_all transact transaction multi)a
  @events_appends ~w(append append! append_multi)a

  defp ago(seconds), do: DateTime.add(@as_of, -seconds, :second)

  defp stalled!(tenant, hours_ago) do
    at = ago(hours_ago * 3600)

    AbsenceFixtures.insert_delivery!(%{
      tenant_id: tenant,
      dispatched_at: at,
      last_event_at: at
    })
  end

  defp queued!(tenant, minutes_ago) do
    at = ago(minutes_ago * 60)

    AbsenceFixtures.insert_delivery!(%{
      tenant_id: tenant,
      status: :queued,
      last_event_type: :queued,
      inserted_at: at,
      last_event_at: at
    })
  end

  defp read(tenant), do: DeliveryAbsence.read_tenant(%{tenant_id: tenant, as_of: @as_of})

  # ------------------------------------------------------------------
  # Scanner: pure function over a source string returning violations.
  # ------------------------------------------------------------------

  defp violations(source) do
    {:ok, ast} = Code.string_to_quoted(source)

    {_ast, acc} =
      Macro.prewalk(ast, [], fn
        {{:., _, [{:__aliases__, _, mods}, fun]}, _, _} = node, acc when is_atom(fun) ->
          acc =
            cond do
              List.last(mods) == :Repo and fun in @repo_writes ->
                [{:repo_write, fun} | acc]

              List.last(mods) == :Events and fun in @events_appends ->
                [{:events_append, fun} | acc]

              mods == [:Ecto, :Multi] ->
                [{:ecto_multi, fun} | acc]

              true ->
                acc
            end

          {node, acc}

        {:__aliases__, _, [:Ecto, :Multi]} = node, acc ->
          {node, [{:ecto_multi, :alias} | acc]}

        {:try, _, _} = node, acc ->
          {node, [{:try, :try} | acc]}

        {:rescue, _} = node, acc ->
          {node, [{:rescue, :rescue} | acc]}

        {:catch, _} = node, acc ->
          {node, [{:catch, :catch} | acc]}

        node, acc ->
          {node, acc}
      end)

    Enum.reverse(acc)
  end

  describe "tenant isolation" do
    test "each tenant sees only its own findings; an empty tenant reads zeros" do
      a_stalled = stalled!("tenant-a", 48)
      a_queued = queued!("tenant-a", 60)
      b_stalled = stalled!("tenant-b", 72)
      b_queued = queued!("tenant-b", 90)
      stalled!("tenant-b", 30)

      a = read("tenant-a")
      b = read("tenant-b")

      assert a.dispatched_unconfirmed.count == 1
      assert a.dispatched_unconfirmed.sample_ids == [a_stalled.id]
      assert a.stuck_queued.count == 1
      assert a.stuck_queued.sample_ids == [a_queued.id]
      assert a.stuck_queued.oldest_inserted_at == a_queued.inserted_at

      assert b.dispatched_unconfirmed.count == 2
      assert b_stalled.id in b.dispatched_unconfirmed.sample_ids
      assert b.stuck_queued.count == 1
      assert b.stuck_queued.sample_ids == [b_queued.id]

      assert MapSet.disjoint?(
               MapSet.new(a.dispatched_unconfirmed.sample_ids ++ a.stuck_queued.sample_ids),
               MapSet.new(b.dispatched_unconfirmed.sample_ids ++ b.stuck_queued.sample_ids)
             )

      c = read("tenant-c")
      assert c.dispatched_unconfirmed == %{count: 0, oldest_dispatched_at: nil, sample_ids: []}
      assert c.stuck_queued == %{count: 0, oldest_inserted_at: nil, sample_ids: []}
    end

    test "a seeded GetFluent-shape stall in one tenant is invisible to another" do
      AbsenceFixtures.getfluent_shape!("tenant-a", @as_of)
      assert read("tenant-a").dispatched_unconfirmed.count > 0
      assert read("tenant-b").dispatched_unconfirmed.count == 0
    end
  end

  describe "tenant guard" do
    test "nil, blank, non-binary and missing tenant_id raise ArgumentError" do
      for bad <- [nil, "", 123, :tenant, ["a"]] do
        assert_raise ArgumentError, fn ->
          DeliveryAbsence.read_tenant(%{tenant_id: bad, as_of: @as_of})
        end

        assert_raise ArgumentError, fn ->
          DeliveryAbsence.read_tenant(tenant_id: bad, as_of: @as_of)
        end
      end

      assert_raise ArgumentError, fn -> DeliveryAbsence.read_tenant(%{as_of: @as_of}) end
      assert_raise ArgumentError, fn -> DeliveryAbsence.read_tenant(as_of: @as_of) end
    end
  end

  describe "read-only structure" do
    test "the real module has no write, event append, Multi, rescue, try or catch" do
      assert violations(File.read!(@source)) == []
    end

    test "scanner flags a Repo write" do
      src = """
      defmodule X do
        def f(cs), do: Mailglass.Repo.insert(cs)
      end
      """

      assert [{:repo_write, :insert}] = violations(src)
    end

    test "scanner flags an event append" do
      src = """
      defmodule X do
        def f(attrs), do: Mailglass.Events.append(attrs)
      end
      """

      assert [{:events_append, :append}] = violations(src)
    end

    test "scanner flags try/rescue around a read" do
      src = """
      defmodule X do
        def f(q) do
          try do
            Mailglass.Repo.all(q)
          rescue
            _ -> []
          end
        end
      end
      """

      found = violations(src)
      assert {:try, :try} in found
      assert {:rescue, :rescue} in found
    end

    test "scanner flags Ecto.Multi" do
      src = """
      defmodule X do
        def f, do: Ecto.Multi.new()
      end
      """

      assert {:ecto_multi, :new} in violations(src)
    end

    test "scanner passes a clean read-only source" do
      src = """
      defmodule X do
        def f(q), do: Mailglass.Repo.all(q)
        def g(q), do: Mailglass.Repo.one(q)
      end
      """

      assert violations(src) == []
    end
  end

  describe "read-only behavior" do
    test "a read leaves Delivery rows, Event rows and updated_at unchanged" do
      stalled!("tenant-a", 48)
      queued!("tenant-a", 60)

      snapshot = fn ->
        {TestRepo.aggregate(Delivery, :count), TestRepo.aggregate(Event, :count),
         TestRepo.one(from(d in Delivery, select: max(d.updated_at)))}
      end

      before = snapshot.()
      result = read("tenant-a")
      assert result.dispatched_unconfirmed.count == 1
      assert result.stuck_queued.count == 1
      assert snapshot.() == before
    end
  end
end
