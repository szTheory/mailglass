# Style for every flow story (owner decision, 2026-11-29). `password_reset.story.exs`
# is the example to copy.
#
#   * A flow shows whole screens, navigation and layout included, rendered through
#     the production screen so it cannot drift. Parts of a screen belong in
#     Areas (`../areas/_areas.index.exs`), single components in Primitives.
#   * Low ceremony: one plain sentence under the title (`doc/0`), and under each
#     state a plain heading (`description`) with one line (`note`). No intro blocks,
#     numbered steps or job-to-be-done framing. Use Storybook's own slots.
#   * Headings are plain phrases a person would say, not "Label: value" pairs.
#   * The lines tell the journey without gaps: say what the person does and what
#     they use to do it (the address they search, the row or button they choose).
#   * No controls of the story's own. The Storybook header picks the theme; a
#     control that is part of the screen stays. Wrap the screen in an element with
#     `data-theme-owner="<flow>-story"` so the picker reaches it.
#   * No code under the states. The review script hides it for this folder.
#   * `container/0` is `:iframe` and `layout/0` is `:one_column`.
defmodule Storybook.Flows do
  @moduledoc false
  use PhoenixStorybook.Index

  def folder_name, do: "Flows"
  def folder_index, do: 3

  def entry("password_reset"), do: [name: "Password reset"]
end
