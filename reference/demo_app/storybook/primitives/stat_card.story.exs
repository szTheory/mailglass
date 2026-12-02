defmodule Storybook.Primitives.StatCard do
  @moduledoc false
  # Canonical stat card: label, no-wrap value, severity. Theme-sensitive (surface
  # + severity color). Template-level data-theme bridge per PROJECT D-08. Covers
  # the gallery's full severity + state enumeration (structural.spec.js): neutral/
  # info/success/warning/error + empty/loading/unavailable + long-label/long-value.
  use PhoenixStorybook.Story, :component

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header: "<p>One count with its name and how much attention it needs.</p>"
    }
  end

  def function, do: &MailglassAdmin.Components.stat_card/1

  def template do
    """
    <div data-theme="mailglass-light" class="mg-admin-root bg-base-100 text-base-content p-md">
      <.psb-variation/>
    </div>
    """
  end

  @dark_template """
  <div data-theme="mailglass-dark" class="mg-admin-root bg-base-100 text-base-content p-md">
    <.psb-variation/>
  </div>
  """

  def variations do
    [
      # Severity sweep (light + dark anchors)
      %Variation{
        id: :neutral_light,
        description: "Nothing to report, light",
        note: "A zero that is good news reads as all clear.",
        attributes: %{label: "Suppressions", value: 0, severity: :neutral}
      },
      %Variation{
        id: :neutral_dark,
        description: "Nothing to report, dark",
        note: "The same card in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Suppressions", value: 0, severity: :neutral}
      },
      %Variation{
        id: :info,
        description: "For information",
        note: "Emails still waiting to be sent.",
        attributes: %{label: "Queued", value: 12, severity: :info}
      },
      %Variation{
        id: :success_light,
        description: "Healthy, light",
        note: "Delivered emails are marked healthy.",
        attributes: %{label: "Delivered", value: "1,204", severity: :success}
      },
      %Variation{
        id: :success_dark,
        description: "Healthy, dark",
        note: "The same card in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Delivered", value: "1,204", severity: :success}
      },
      %Variation{
        id: :warning,
        description: "Needs attention",
        note: "Delayed emails ask you to take a look.",
        attributes: %{label: "Delayed", value: 7, severity: :warning}
      },
      %Variation{
        id: :error_light,
        description: "A problem, light",
        note: "Bounced emails are marked as a problem.",
        attributes: %{label: "Bounced", value: 38, severity: :error}
      },
      %Variation{
        id: :error_dark,
        description: "A problem, dark",
        note: "The same card in the dark theme.",
        template: @dark_template,
        attributes: %{label: "Bounced", value: 38, severity: :error}
      },
      # Lifecycle states
      %Variation{
        id: :empty,
        description: "No data yet",
        note: "Nothing has been counted, so no number is shown.",
        attributes: %{label: "Complaints", state: :empty, show_severity: false}
      },
      %Variation{
        id: :loading,
        description: "Still loading",
        note: "The count has not arrived yet.",
        attributes: %{label: "Delivered", state: :loading, show_severity: false}
      },
      %Variation{
        id: :unavailable,
        description: "Unavailable",
        note: "The count cannot be read, so no number is shown.",
        attributes: %{label: "Opened", state: :unavailable, show_severity: false}
      },
      # Overflow stress
      %Variation{
        id: :long_label,
        description: "A long name",
        note: "The name wraps onto more lines above its count.",
        attributes: %{
          label: "Emails the receiving server accepted in the last 30 days",
          value: "18,402",
          severity: :success
        }
      },
      %Variation{
        id: :long_value,
        description: "A very large count",
        note: "All the digits stay inside the card.",
        attributes: %{label: "Events recorded", value: "48,213,907,562", severity: :info}
      }
    ]
  end
end
