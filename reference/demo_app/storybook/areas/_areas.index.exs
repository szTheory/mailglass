# Areas are parts of a screen, each rendered from its production components.
# A whole screen in a journey belongs in Flows (`../flows/_flows.index.exs`).
# Area stories keep the code listing under each state.
#
# Copy and data (owner decision, 2026-11-30). They apply to every story page.
#
#   * A preview shows only what a user of the product would see: the real component
#     with realistic data. No injected headings, narration, job statements,
#     disclaimers or test words. Test hooks belong on the frame around the component
#     (the variation `template`), and bookkeeping stays out of `attributes`.
#   * Words go in Storybook's own slots: one plain sentence under the page title
#     (`doc/0`), and for each state a plain heading (`description`, never a raw id or
#     "Label: value") with one short line (`note`) saying what is on screen and why
#     it matters. Every claim must be true of what is rendered.
#   * Data reads like a believable email product: plausible companies, addresses on
#     reserved domains (example.com, *.example), subjects, mailers, ids and times. A
#     stress state uses a realistic value at the same boundary (a long company name,
#     a non-ASCII name, a long provider id). Hostile input is tested, not shown.
defmodule Storybook.Areas do
  @moduledoc false
  use PhoenixStorybook.Index

  def folder_name, do: "Areas"
  def folder_index, do: 2

  def entry("account_scope"), do: [name: "Account scope"]
  def entry("delivery_absence"), do: [name: "Delivery reports"]
  def entry("delivery_investigation"), do: [name: "Delivery investigation"]
  def entry("health_overview"), do: [name: "Health overview"]
  def entry("inbound_evidence"), do: [name: "Inbound evidence"]
  def entry("preview_authoring"), do: [name: "Preview authoring"]
  def entry("preview_chrome"), do: [name: "Preview chrome"]
end
