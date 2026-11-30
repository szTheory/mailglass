# Areas are parts of a screen, each rendered from its production components.
# A whole screen in a journey belongs in Flows (`../flows/_flows.index.exs`).
# Area stories keep the code listing under each state.
defmodule Storybook.Areas do
  @moduledoc false
  use PhoenixStorybook.Index

  def folder_name, do: "Areas"
  def folder_index, do: 2

  def entry("account_scope"), do: [name: "Account scope"]
  def entry("delivery_investigation"), do: [name: "Delivery investigation"]
  def entry("health_overview"), do: [name: "Health overview"]
  def entry("inbound_evidence"), do: [name: "Inbound evidence"]
  def entry("preview_authoring"), do: [name: "Preview authoring"]
  def entry("preview_chrome"), do: [name: "Preview chrome"]
end
