defmodule Mailglass.Components.MailClientDefensesTest do
  @moduledoc """
  Mail-client override defenses asserted against rendered component output
  (Phase 186 TRUTH-02), not against source text.

  Each defense is checked by a detector that parses the rendered HTML and reads
  the `style` attribute of the specific element, so a defense present on the
  wrong element does not satisfy it. Each detector has mutation teeth: the
  mutation is applied to real rendered HTML, must change the string, and must
  flip the detector from true to false. A detector run over HTML that lacks its
  element is false, never vacuously true.

  The shipped container is fluid, so the rendered output has no fixed 600 width
  attribute. ROADMAP Phase 186 success criterion 5 and REQUIREMENTS TRUTH-02
  were amended to name "the fluid `max-width:600px` container", and this test
  pins exactly that wording: inner table `width="100%"` plus
  `max-width:600px;width:100%`. No component was changed, because a fixed width
  would regress mobile layout.
  """

  use ExUnit.Case, async: true

  alias Mailglass.Components
  alias Mailglass.Components.Layout

  @no_underline "text-decoration:none"
  @underline "text-decoration:underline"
  @mso_rule "mso-line-height-rule:exactly"
  @max_width "max-width:600px"
  @full_width "width:100%"
  @inner_table_head ~s(width="100%" border="0" cellpadding="0" cellspacing="0" style="max-width:600px)

  setup do
    Mailglass.Config.validate_at_boot!()
    :ok
  end

  # -- rendering -------------------------------------------------------------

  defp render(component, assigns) do
    assigns
    |> component.()
    |> Phoenix.HTML.Safe.to_iodata()
    |> IO.iodata_to_binary()
  end

  defp slot_assigns(content) do
    %{
      class: nil,
      rest: %{},
      __changed__: nil,
      inner_block: [
        %{__slot__: :inner_block, inner_block: fn _, _ -> content end}
      ]
    }
  end

  defp button_html do
    render(
      &Components.button/1,
      Map.merge(slot_assigns("Go"), %{
        variant: "primary",
        tone: "glass",
        rest: %{href: "https://example.com"}
      })
    )
  end

  defp link_html do
    render(
      &Components.link/1,
      Map.merge(slot_assigns("Docs"), %{tone: "glass", rest: %{href: "https://example.com"}})
    )
  end

  defp layout_html do
    render(&Layout.email_layout/1, Map.merge(slot_assigns("x"), %{lang: "en", title: nil}))
  end

  defp section_html do
    render(
      &Components.section/1,
      Map.merge(slot_assigns("Section"), %{bg: "paper", bg_hex: nil, padding: "24px", rest: %{}})
    )
  end

  defp heading_html do
    render(
      &Components.heading/1,
      Map.merge(slot_assigns("Title"), %{level: 1, align: "left", tone: "ink"})
    )
  end

  defp text_html do
    render(
      &Components.text/1,
      Map.merge(slot_assigns("Copy"), %{size: "base", tone: "ink", align: "left"})
    )
  end

  defp container_html, do: render(&Components.container/1, slot_assigns("x"))

  # -- detectors (pure; parse the element, never the whole document) ----------

  defp nodes(html, selector) do
    html |> Floki.parse_fragment!() |> Floki.find(selector)
  end

  defp declarations(node) do
    node
    |> Floki.attribute("style")
    |> Enum.flat_map(&String.split(&1, ";"))
    |> Enum.map(&(&1 |> String.replace(~r/\s*:\s*/, ":") |> String.trim()))
    |> Enum.reject(&(&1 == ""))
  end

  defp any_with_decl?(html, selector, decl) do
    html |> nodes(selector) |> Enum.any?(&(decl in declarations(&1)))
  end

  # The button anchor sits outside the `<!--[if mso]>` comment, so it is a real node.
  defp button_no_underline?(html), do: any_with_decl?(html, "a", @no_underline)

  defp link_underlined?(html) do
    anchors = nodes(html, "a")
    spans = nodes(html, "a span")

    anchors != [] and spans != [] and
      Enum.all?(anchors ++ spans, &(@underline in declarations(&1)))
  end

  defp layout_reset?(html) do
    html
    |> nodes("style")
    |> Enum.map(&Floki.text/1)
    |> Enum.any?(fn css ->
      case Regex.run(~r/(?:^|[}\s])a\s*\{([^}]*)\}/, css) do
        [_, body] -> String.replace(body, ~r/\s+/, "") =~ "text-decoration:none"
        _ -> false
      end
    end)
  end

  defp section_mso?(html), do: any_with_decl?(html, "td", @mso_rule)
  defp heading_mso?(html), do: any_with_decl?(html, "h1", @mso_rule)
  defp text_mso?(html), do: any_with_decl?(html, "p", @mso_rule)

  defp fluid_container?(html) do
    html
    |> nodes("table")
    |> Enum.any?(fn table ->
      decls = declarations(table)

      @max_width in decls and @full_width in decls and
        Floki.attribute(table, "width") == ["100%"]
    end)
  end

  @detectors ~w(button_no_underline? link_underlined? layout_reset? section_mso?
                heading_mso? text_mso? fluid_container?)a

  defp detect(:button_no_underline?, html), do: button_no_underline?(html)
  defp detect(:link_underlined?, html), do: link_underlined?(html)
  defp detect(:layout_reset?, html), do: layout_reset?(html)
  defp detect(:section_mso?, html), do: section_mso?(html)
  defp detect(:heading_mso?, html), do: heading_mso?(html)
  defp detect(:text_mso?, html), do: text_mso?(html)
  defp detect(:fluid_container?, html), do: fluid_container?(html)

  # -- shipped defenses ------------------------------------------------------

  describe "defenses present in rendered output" do
    test "text-decoration: none on the button anchor and the layout reset" do
      assert button_no_underline?(button_html())
      assert layout_reset?(layout_html())
    end

    test "text-decoration: underline on the link anchor and its span" do
      assert link_underlined?(link_html())
    end

    test "mso-line-height-rule: exactly on section, heading and text" do
      assert section_mso?(section_html())
      assert heading_mso?(heading_html())
      assert text_mso?(text_html())
    end

    test "the container is fluid: width 100 percent with a 600px maximum" do
      html = container_html()

      assert fluid_container?(html)
      refute html =~ ~s(width="600")
    end
  end

  # -- mutation teeth --------------------------------------------------------

  describe "mutation teeth" do
    defp assert_flips(name, html, mutated) do
      assert detect(name, html), "#{name} must hold on the real output"
      refute mutated == html, "the mutation for #{name} did not change the HTML"
      refute detect(name, mutated), "#{name} still true after the defense was removed"
    end

    test "stripping text-decoration:none from the button flips the detector" do
      html = button_html()
      assert_flips(:button_no_underline?, html, String.replace(html, @no_underline <> ";", ""))
    end

    test "swapping underline for none on the link flips the detector" do
      html = link_html()
      assert_flips(:link_underlined?, html, String.replace(html, @underline, @no_underline))
    end

    test "deleting the layout reset declaration flips the detector" do
      html = layout_html()

      assert_flips(
        :layout_reset?,
        html,
        String.replace(
          html,
          "a { color: inherit; text-decoration: none; }",
          "a { color: inherit; }"
        )
      )
    end

    test "removing mso-line-height-rule from section flips the detector" do
      html = section_html()
      assert_flips(:section_mso?, html, String.replace(html, @mso_rule <> ";", ""))
    end

    test "removing mso-line-height-rule from heading flips the detector" do
      html = heading_html()
      assert_flips(:heading_mso?, html, String.replace(html, @mso_rule <> ";", ""))
    end

    test "removing mso-line-height-rule from text flips the detector" do
      html = text_html()
      assert_flips(:text_mso?, html, String.replace(html, @mso_rule <> ";", ""))
    end

    test "changing max-width:600px to none flips the container detector" do
      html = container_html()
      assert_flips(:fluid_container?, html, String.replace(html, @max_width, "max-width:none"))
    end

    test "dropping the inner table width=100% attribute flips the container detector" do
      html = container_html()

      mutated =
        String.replace(
          html,
          @inner_table_head,
          ~s(border="0" cellpadding="0" cellspacing="0" style="max-width:600px)
        )

      assert_flips(:fluid_container?, html, mutated)
    end
  end

  # -- no vacuity ------------------------------------------------------------

  describe "no vacuity" do
    for name <- @detectors, html <- ["", "<div>unrelated</div>"] do
      test "#{name} is false over #{inspect(html)}" do
        refute detect(unquote(name), unquote(html))
      end
    end
  end
end
