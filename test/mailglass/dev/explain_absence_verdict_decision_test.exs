defmodule Mix.Tasks.Mailglass.Dev.ExplainAbsenceVerdictDecisionTest do
  use ExUnit.Case, async: true

  alias Mix.Tasks.Mailglass.Dev.ExplainAbsence, as: Task

  defp scenario(probe, baseline, other \\ 0) do
    %{
      probe: %{p50_ms: probe},
      baseline: %{p50_ms: baseline},
      recent_dispatches: %{p50_ms: other},
      judged_dispatches: %{p50_ms: other},
      unconfirmed_count: %{p50_ms: other}
    }
  end

  test "skips at comfortable and at exactly-threshold values" do
    assert {:skip, _} = Task.decide_verdict(scenario(120, 400))
    assert {:skip, _} = Task.decide_verdict(scenario(250, 1000))
  end

  test "adds the delivered_at index when the probe trips" do
    assert {:add_v07, why} = Task.decide_verdict(scenario(251, 10))
    assert why =~ "delivered_at"
    refute why =~ "dispatched_at DESC"
  end

  test "adds the dispatched_at index when only the baseline trips" do
    assert {:add_v07, why} = Task.decide_verdict(scenario(10, 1001))
    assert why =~ "dispatched_at"
    refute why =~ "delivered_at DESC"
  end

  test "names both indexes when both trip" do
    assert {:add_v07, why} = Task.decide_verdict(scenario(300, 2000))
    assert why =~ "delivered_at DESC"
    assert why =~ "dispatched_at DESC"
  end

  test "uses the worst scenario per query" do
    scenarios = [scenario(40, 10), scenario(90, 10), scenario(310, 10)]
    assert {:add_v07, why} = Task.decide_verdict(scenarios)
    assert why =~ "310"
  end

  test "informational queries never change the decision" do
    assert {:skip, _} = Task.decide_verdict(scenario(10, 10, 99_999))
  end

  test "parse_target/1" do
    assert Task.parse_target(nil) == :absence
    assert Task.parse_target("absence") == :absence
    assert Task.parse_target("verdict") == :verdict
    assert {:error, _} = Task.parse_target("other")
  end

  test "phase 186 helpers are unchanged" do
    assert Task.safe_database?("mailglass_test_explain_187")
    refute Task.safe_database?("mailglass_test")

    assert Task.cleanup_line("mailglass_test_explain_187", 0) ==
             {:ok, "Cleanup: dropped mailglass_test_explain_187; pg_database count after drop: 0"}

    assert {:error, _} = Task.cleanup_line("x_explain", 1)
    assert Task.exit_status({:skip, "x"}) == 0
    assert Task.exit_status({:add_v07, "x"}) == 0
    assert Task.exit_status({:error, "x"}) == 1
  end
end
