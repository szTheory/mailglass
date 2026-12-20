defmodule Mailglass.Dev.ExplainAbsenceDecisionTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Mailglass.Dev.ExplainAbsence, as: Gate

  defp measured(p50, removed, rows, stuck \\ %{p50_ms: 10.0, removed: 0, rows: 1}) do
    %{candidate: %{p50_ms: p50, removed: removed, rows: rows}, stuck_queued: stuck}
  end

  test "skips when p50 is low and removal ratio is small" do
    assert {:skip, _} = Gate.decide(measured(54, 4_430, 14_809))
  end

  test "adds above 250 ms and skips at exactly 250 ms" do
    assert {:add_v07, _} = Gate.decide(measured(251, 10, 1_000))
    assert {:skip, _} = Gate.decide(measured(250, 10, 1_000))
  end

  test "adds when the heap filter removes more than half of fetched rows" do
    assert {:add_v07, _} = Gate.decide(measured(60, 6_000, 1_000))
  end

  test "stuck-queued removal ratio never changes the decision" do
    stuck = %{p50_ms: 900.0, removed: 99_999, rows: 1}
    assert {:skip, why} = Gate.decide(measured(54, 4_430, 14_809, stuck))
    assert why =~ "informational"
  end

  test "parse_filter_stats extracts removed and returned rows" do
    plan = """
    Aggregate  (cost=1.00..2.00 rows=1 width=24) (actual time=50.1..50.1 rows=1 loops=1)
      ->  Bitmap Heap Scan on mailglass_deliveries d0  (cost=1.00..2.00 rows=1 width=16) (actual time=3.2..48.0 rows=14809 loops=1)
            Filter: (terminal = false)
            Rows Removed by Filter: 4430
    """

    assert %{removed: 4_430, rows: 14_809} = Gate.parse_filter_stats(plan)

    assert %{removed: nil, rows: nil} =
             Gate.parse_filter_stats("Seq Scan on x (actual time=0.1..0.2 rows=3 loops=1)")
  end

  test "parse_filter_stats pairs removed and rows from the same node in a multi-node plan" do
    plan = """
    Gather  (cost=1.00..2.00 rows=10 width=8) (actual time=1.0..9.0 rows=500 loops=1)
      ->  Parallel Seq Scan on a  (cost=0.00..1.00 rows=5 width=8) (actual time=0.1..8.0 rows=100 loops=3)
            Filter: (x)
            Rows Removed by Filter: 40
      ->  Parallel Bitmap Heap Scan on b  (cost=0.00..1.00 rows=5 width=8) (actual time=0.1..8.0 rows=7000 loops=3)
            Filter: (y)
            Rows Removed by Filter: 9000
            ->  Bitmap Index Scan on i  (cost=0.00..1.00 rows=5 width=0) (actual time=0.1..0.2 rows=16000 loops=1)
    """

    # Summed removed (9040) over the first node's rows (100) would give ratio 0.99;
    # the consistent pair is the largest-removal node: 9000 removed vs 7000 rows.
    assert %{removed: 9_000, rows: 7_000} = Gate.parse_filter_stats(plan)
  end

  test "database guard" do
    refute Gate.safe_database?("mailglass_test")
    refute Gate.safe_database?("production")
    refute Gate.safe_database?(nil)
    assert Gate.safe_database?("mailglass_test_explain_186")
  end

  test "cleanup_line only for a verified zero count" do
    assert {:ok, "Cleanup: dropped mailglass_test_explain_186; pg_database count after drop: 0"} =
             Gate.cleanup_line("mailglass_test_explain_186", 0)

    assert {:error, _} = Gate.cleanup_line("mailglass_test_explain_186", 1)
    assert {:error, _} = Gate.cleanup_line("mailglass_test_explain_186", nil)
    assert {:error, _} = Gate.cleanup_line("mailglass_test_explain_186", "0")
  end

  test "exit status is 0 for both decisions and 1 for failures" do
    assert 0 = Gate.exit_status({:skip, "x"})
    assert 0 = Gate.exit_status({:add_v07, "x"})
    assert 1 = Gate.exit_status({:error, "x"})

    for count <- [1, nil, "0"] do
      assert 1 = "mailglass_test_explain_186" |> Gate.cleanup_line(count) |> Gate.exit_status()
    end
  end
end
