# The sidebar is ordered by level: Foundations, then the Primitives (1), Areas (2)
# and Flows (3) folders. Each folder sets its own `folder_index`.
defmodule Storybook.Root do
  @moduledoc false
  use PhoenixStorybook.Index

  def entry("foundations"), do: [name: "Foundations", index: 0]
end
