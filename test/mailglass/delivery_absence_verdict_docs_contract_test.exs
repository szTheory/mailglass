defmodule Mailglass.DeliveryAbsenceVerdictDocsContractTest do
  use ExUnit.Case, async: true

  alias Mailglass.Operator.DeliveryAbsence

  @heading "## Delivery Absence Verdict Contract"
  @positive_sentence "Only `:confirmed_flowing` is positive"

  describe "docs/api_stability.md verdict contract" do
    test "documents the compiled verdicts, reasons and defaults" do
      section = stability_section()

      assert check(
               section,
               DeliveryAbsence.verdicts(),
               DeliveryAbsence.verdict_reasons(),
               DeliveryAbsence.verdict_defaults()
             ) == []

      assert length(DeliveryAbsence.verdicts()) == 7
    end

    test "states the result keys and that thresholds are not config keys" do
      section = stability_section()

      for key <- ~w(verdict reason evidence as_of window) do
        assert section =~ "`#{key}`"
      end

      assert section =~ "options of `verdict/2`"

      assert section =~ "are\nnot `Mailglass.Config` keys" or
               section =~ "not `Mailglass.Config` keys"

      assert section =~ "`:unavailable`"
      assert section =~ "`:quiet`"
    end

    test "the stable surface list names verdict/2" do
      assert File.read!("docs/api_stability.md") =~ "`Mailglass.Operator.DeliveryAbsence.verdict/2`"
    end

    test "the moduledoc names every verdict and the positive-only rule" do
      {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} = Code.fetch_docs(DeliveryAbsence)

      for verdict <- DeliveryAbsence.verdicts() do
        assert moduledoc =~ inspect(verdict)
      end

      assert moduledoc =~ @positive_sentence
    end

    test "teeth: the checker flags each kind of drift" do
      section = stability_section()
      verdicts = DeliveryAbsence.verdicts()
      reasons = DeliveryAbsence.verdict_reasons()
      defaults = DeliveryAbsence.verdict_defaults()

      missing_row = drop_line(section, "| `:silent` |")
      assert missing_row != section
      assert Enum.any?(check(missing_row, verdicts, reasons, defaults))

      extra_row =
        String.replace(
          section,
          "| `:unavailable` | no |",
          "| `:healthy` | no | x | `:y` |\n| `:unavailable` | no |"
        )

      assert extra_row != section
      assert Enum.any?(check(extra_row, verdicts, reasons, defaults))

      quiet_positive = String.replace(section, "| `:quiet` | no |", "| `:quiet` | yes |")
      assert quiet_positive != section
      assert Enum.any?(check(quiet_positive, verdicts, reasons, defaults))

      changed_default =
        String.replace(section, "| `min_dispatches` | 10 |", "| `min_dispatches` | 11 |")

      assert changed_default != section
      assert Enum.any?(check(changed_default, verdicts, reasons, defaults))

      no_sentence = String.replace(section, @positive_sentence, "Some verdicts are positive")
      assert no_sentence != section
      assert Enum.any?(check(no_sentence, verdicts, reasons, defaults))
    end
  end

  @delivered_names [
    {"Postmark", "Delivery"},
    {"SendGrid", "delivered"},
    {"Mailgun", "delivered"},
    {"Resend", "email.delivered"},
    {"SES", "Delivery"}
  ]

  describe "guides/webhooks.md delivered events subsection" do
    test "exists once, before the multi-tenant section" do
      guide = File.read!("guides/webhooks.md")
      heading = "### Delivered events must be enabled"

      assert length(String.split(guide, "\n" <> heading <> "\n")) == 2
      {before_idx, _} = :binary.match(guide, heading)
      {tenant_idx, _} = :binary.match(guide, "## 2. Multi-tenant patterns")
      assert before_idx < tenant_idx
    end

    test "passes the guide checker" do
      assert check_guide(guide_subsection()) == []
    end

    test "teeth: the guide checker flags each kind of drift" do
      sub = guide_subsection()

      no_provider = String.replace(sub, "`email.delivered`", "`email.other`")
      assert no_provider != sub
      assert Enum.any?(check_guide(no_provider))

      no_cannot_see =
        String.replace(sub, "cannot see provider-side configuration", "sees everything")

      assert no_cannot_see != sub
      assert Enum.any?(check_guide(no_cannot_see))

      no_unconfirmable = String.replace(sub, "`:unconfirmable`", "`:fine`")
      assert no_unconfirmable != sub
      assert Enum.any?(check_guide(no_unconfirmable))
    end
  end

  # -- helpers ---------------------------------------------------------------

  defp stability_section do
    doc = File.read!("docs/api_stability.md")
    [_, rest] = String.split(doc, @heading <> "\n", parts: 2)
    [section | _] = String.split(rest, "\n## ", parts: 2)
    section
  end

  defp guide_subsection do
    guide = File.read!("guides/webhooks.md")
    [_, rest] = String.split(guide, "### Delivered events must be enabled\n", parts: 2)
    [sub | _] = String.split(rest, "\n## ", parts: 2)
    sub
  end

  defp drop_line(text, prefix) do
    text
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(&1, prefix))
    |> Enum.join("\n")
  end

  defp atoms(text), do: ~r/`(:[a-z_]+)`/ |> Regex.scan(text) |> Enum.map(fn [_, a] -> a end)

  defp check(section, verdicts, reasons, defaults) do
    rows =
      for line <- String.split(section, "\n"),
          [_, verdict, positive, _meaning, reason_cell] <-
            [Regex.run(~r/^\| `(:[a-z_]+)` \| (yes|no) \| (.*) \| (.*) \|$/, line)] do
        {verdict, positive, atoms(reason_cell)}
      end

    documented = Enum.map(rows, &elem(&1, 0))
    expected = Enum.map(verdicts, &inspect/1)

    doc_defaults =
      for [_, key, num] <- Regex.scan(~r/^\| `([a-z_]+)` \| (\d+) \|$/m, section),
          into: %{},
          do: {key, String.to_integer(num)}

    expected_defaults = Map.new(defaults, fn {k, v} -> {Atom.to_string(k), v} end)

    []
    |> add(Enum.sort(documented) != Enum.sort(expected), "verdict set differs from code")
    |> add(
      Enum.sort(for({v, "yes", _} <- rows, do: v)) != [":confirmed_flowing"],
      "positive set must be exactly :confirmed_flowing"
    )
    |> add(
      Enum.any?(rows, fn {v, _, rs} ->
        expected_reasons =
          reasons
          |> Enum.find_value([], fn {k, rs} -> if inspect(k) == v, do: rs end)
          |> Enum.map(&inspect/1)

        Enum.sort(rs) != Enum.sort(expected_reasons)
      end),
      "reasons differ from code"
    )
    |> add(doc_defaults != expected_defaults, "defaults differ from code")
    |> add(not String.contains?(section, @positive_sentence), "positive-only sentence missing")
  end

  defp add(problems, true, message), do: problems ++ [message]
  defp add(problems, false, _message), do: problems

  defp check_guide(sub) do
    []
    |> add(
      Enum.any?(@delivered_names, fn {provider, event} ->
        not (sub =~ provider and sub =~ "`#{event}`")
      end),
      "provider delivered event missing"
    )
    |> add(not (sub =~ "`:delivered`"), "normalized :delivered missing")
    |> add(not (sub =~ "cannot see provider-side configuration"), "cannot-see sentence missing")
    |> add(
      not (sub =~ "provider's own current documentation"),
      "host-responsibility wording missing"
    )
    |> add(
      not (sub =~ "`:unconfirmable`" and sub =~ "30 days"),
      ":unconfirmable explanation missing"
    )
    |> add(not (sub =~ "api_stability.md"), "link to verdict contract missing")
  end
end
