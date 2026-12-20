defmodule Mailglass.Operator.DeliveryAbsenceExitCodeTest do
  use ExUnit.Case, async: true

  alias Mailglass.Operator.DeliveryAbsence

  # Written out here, independent of lib, so a wrong table in lib cannot agree
  # with itself.
  @expected %{
    confirmed_flowing: 0,
    quiet: 0,
    stalled: 1,
    silent: 1,
    unconfirmable: 2,
    insufficient_data: 2,
    unavailable: 2
  }

  # Pure drift checker: returns the list of problems for a table and verdict list.
  defp drift(table, verdicts) do
    keys = Map.keys(table)

    Enum.map(verdicts -- keys, &{:missing, &1}) ++
      Enum.map(keys -- verdicts, &{:extra, &1}) ++
      for({verdict, code} <- table, code not in [0, 1, 2], do: {:out_of_range, verdict}) ++
      for(
        {verdict, code} <- table,
        verdict not in [:confirmed_flowing, :quiet],
        code == 0,
        do: {:non_positive_mapped_to_zero, verdict}
      )
  end

  test "exit_code/1 equals the literal table for all seven verdicts" do
    assert map_size(@expected) == 7

    for {verdict, code} <- @expected do
      assert DeliveryAbsence.exit_code(verdict) == code, "#{verdict} must exit #{code}"
    end
  end

  test "exit_codes/0 has exactly one key per verdict, codes in 0..2, and only flowing and quiet are 0" do
    table = DeliveryAbsence.exit_codes()

    assert Enum.sort(Map.keys(table)) == Enum.sort(DeliveryAbsence.verdicts())
    assert Enum.all?(Map.values(table), &(&1 in [0, 1, 2]))

    zero = for {verdict, 0} <- table, do: verdict
    assert Enum.sort(zero) == [:confirmed_flowing, :quiet]

    for verdict <- [:stalled, :silent, :unconfirmable, :insufficient_data, :unavailable] do
      refute DeliveryAbsence.exit_code(verdict) == 0
    end

    assert drift(table, DeliveryAbsence.verdicts()) == []
  end

  test "an unknown atom maps to 2 and a non-atom raises" do
    assert DeliveryAbsence.exit_code(:future_verdict) == 2
    assert DeliveryAbsence.exit_code(nil) == 2

    assert_raise FunctionClauseError, fn -> DeliveryAbsence.exit_code("stalled") end
    assert_raise FunctionClauseError, fn -> DeliveryAbsence.exit_code(1) end
  end

  describe "the drift checker has teeth" do
    @verdicts Map.keys(@expected)

    test "passes the expected table" do
      assert drift(@expected, @verdicts) == []
    end

    test "flags a missing verdict" do
      assert {:missing, :silent} in drift(Map.delete(@expected, :silent), @verdicts)
    end

    test "flags an extra key" do
      assert {:extra, :new_one} in drift(Map.put(@expected, :new_one, 2), @verdicts)
    end

    test "flags an out-of-range code" do
      assert {:out_of_range, :stalled} in drift(%{@expected | stalled: 3}, @verdicts)
    end

    test "flags unavailable mapped to zero" do
      assert {:non_positive_mapped_to_zero, :unavailable} in drift(
               %{@expected | unavailable: 0},
               @verdicts
             )
    end
  end
end
