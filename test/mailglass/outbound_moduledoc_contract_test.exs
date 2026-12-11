defmodule Mailglass.OutboundModuledocContractTest do
  @moduledoc """
  Pins the `Mailglass.Outbound` moduledoc to what the code does: any sentence
  that mentions a queued row together with reconciliation must negate the
  claim in one of two tied shapes, and every `Mailglass.` module or function
  the doc names must resolve to a callable that exists.
  """

  use ExUnit.Case, async: true

  # N1: the queued row is the subject of a negated auto-reconcile predicate.
  @n1 ~r/queued.*\bnot (?:currently )?auto-reconciled/i
  # N2: the Reconciler is explicitly contrasted with a queued Delivery.
  @n2 ~r/\bnot an? (?:orphan )?Delivery\b.*queued/i

  @ref_regex ~r/`(Mailglass(?:\.[A-Z][A-Za-z0-9]*)+)(?:\.([a-z_][A-Za-z0-9_]*[!?]?)\/(\d+))?`/

  defp moduledoc! do
    {:docs_v1, _, _, _, %{"en" => doc}, _, _} = Code.fetch_docs(Mailglass.Outbound)
    doc
  end

  defp sentences(doc) do
    doc
    |> String.split(~r/\n\s*\n/)
    |> Enum.map(&(&1 |> String.split() |> Enum.join(" ")))
    |> Enum.flat_map(&String.split(&1, ~r/(?<=[.!?])\s+/))
  end

  defp claim_violations(doc) do
    for sentence <- sentences(doc),
        sentence =~ ~r/queued/i,
        sentence =~ ~r/reconcil/i,
        not (sentence =~ @n1 or sentence =~ @n2),
        do: {:unnegated_reconcile_claim, sentence}
  end

  defp reference_violations(doc) do
    for [_, mod, fun, arity] <- pad(Regex.scan(@ref_regex, doc)),
        reason = unresolved(mod, fun, arity),
        do: {reason, mod, fun, arity}
  end

  # Regex.scan drops trailing unmatched groups; normalize to four elements.
  defp pad(matches),
    do: Enum.map(matches, fn m -> m ++ List.duplicate("", 4 - length(m)) end)

  defp unresolved(mod_name, fun, arity) do
    module = Module.concat([mod_name])

    cond do
      mod_name == "Mailglass.Outbound.Worker" and not Code.ensure_loaded?(Oban.Worker) ->
        nil

      not match?({:module, _}, Code.ensure_loaded(module)) ->
        :missing_module

      fun == "" ->
        nil

      not function_exported?(module, String.to_atom(fun), String.to_integer(arity)) ->
        :missing_function

      true ->
        nil
    end
  end

  describe "the real moduledoc" do
    test "names the reconciler and the detection mechanism" do
      doc = moduledoc!()
      assert doc =~ "Mailglass.Events.Reconciler"
      assert doc =~ "Mailglass.Operator.DeliveryAbsence"
    end

    test "makes no un-negated queued reconciliation claim" do
      assert claim_violations(moduledoc!()) == []
    end

    test "every named Mailglass module and function resolves" do
      doc = moduledoc!()
      assert Regex.scan(@ref_regex, doc) != []
      assert reference_violations(doc) == []
    end

    test "keeps the pin owned by docs_contract_test" do
      doc = moduledoc!()
      assert doc =~ "not currently auto-reconciled"
      refute doc =~ ~r/reconcilable via.*Mailglass\.Events\.Reconciler/s
    end

    test "names read_tenant/1 as a callable that exists" do
      Code.ensure_loaded!(Mailglass.Operator.DeliveryAbsence)
      assert function_exported?(Mailglass.Operator.DeliveryAbsence, :read_tenant, 1)
    end
  end

  describe "claim checker teeth" do
    test "flags a negated-but-false sentence" do
      doc = "The Reconciler reconciles orphan `:queued` rows, not webhook events."
      assert [{:unnegated_reconcile_claim, _}] = claim_violations(doc)
    end

    test "flags an unbackticked sentence" do
      assert [{:unnegated_reconcile_claim, _}] =
               claim_violations("Reconciler reconciles orphaned queued Deliveries.")
    end

    test "flags a plain colon-queued sentence" do
      assert [{:unnegated_reconcile_claim, _}] =
               claim_violations("The Reconciler reconciles orphan :queued rows.")
    end

    test "flags a nonexistent module" do
      doc = "See `Mailglass.Events.Nonexistent` for details."
      assert [{:missing_module, "Mailglass.Events.Nonexistent", _, _}] = reference_violations(doc)
    end

    test "flags a nonexistent function" do
      doc = "See `Mailglass.Operator.DeliveryAbsence.no_such_function/1`."

      assert [{:missing_function, "Mailglass.Operator.DeliveryAbsence", "no_such_function", "1"}] =
               reference_violations(doc)
    end

    test "passes an N1 sentence" do
      doc = "An orphan `:queued` Delivery row is not currently auto-reconciled."
      assert claim_violations(doc) == []
    end

    test "passes an N2 sentence" do
      doc =
        "`Mailglass.Events.Reconciler` resolves orphan webhook rows, not a Delivery stuck at `:queued`."

      assert claim_violations(doc) == []
    end
  end
end
