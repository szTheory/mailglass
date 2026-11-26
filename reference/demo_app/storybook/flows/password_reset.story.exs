defmodule Storybook.Flows.PasswordReset do
  @moduledoc false
  use PhoenixStorybook.Story, :component

  alias MailglassDemo.PasswordResetScenarios

  def container, do: :iframe

  # One column: beside the source listing, the page centres a short state far down
  # an empty frame and shows every state at phone width.
  def layout, do: :one_column

  # The theme owner is shared with the Delivery investigation story: the review
  # script knows a closed list of owners. The sandbox centres its content, so the
  # owner takes the full width; otherwise a narrow state or an overlay collapses it.
  def template do
    """
    <div data-theme-owner="delivery-investigation-story" data-theme-preference="system" data-theme-resolved="light" data-theme-os="light" data-theme="mailglass-light" style="min-height: 900px; width: 100%" class="mg-admin-root bg-base-100 p-md text-base-content">
      <style>
        [data-theme-owner="delivery-investigation-story"] .mg-overlay-scrim { inset-block-start: 96px; }
        [data-theme-owner="delivery-investigation-story"] .mg-detail-panel {
          inset-block-start: 96px;
          height: calc(100% - 96px);
          max-height: calc(100% - 96px);
        }
        [data-theme-owner="delivery-investigation-story"] [data-testid="password-reset-flow"] { padding-block-start: 104px; }
      </style>
      <fieldset aria-label="Review theme" data-testid="delivery-investigation-review-theme" style="position: fixed; top: 8px; left: 8px; z-index: 1000; display: flex; flex-wrap: wrap; max-width: calc(100% - 16px); gap: 4px; margin: 0; padding: 4px; border: 1px solid var(--color-base-300); border-radius: 8px; background: var(--color-base-100); color: var(--color-base-content); box-shadow: var(--shadow-overlay);">
        <legend style="padding: 0 4px;">Review theme</legend>
        <label style="display: flex; align-items: center; gap: 4px; min-width: 64px; min-height: 44px; padding: 0 6px; cursor: pointer;"><input type="radio" name="delivery-investigation-review-theme" value="light" style="width: 16px; height: 16px;">Light</label>
        <label style="display: flex; align-items: center; gap: 4px; min-width: 64px; min-height: 44px; padding: 0 6px; cursor: pointer;"><input type="radio" name="delivery-investigation-review-theme" value="dark" style="width: 16px; height: 16px;">Dark</label>
        <label style="display: flex; align-items: center; gap: 4px; min-width: 64px; min-height: 44px; padding: 0 6px; cursor: pointer;"><input type="radio" name="delivery-investigation-review-theme" value="system" checked style="width: 16px; height: 16px;">System</label>
      </fieldset>
      <.psb-variation/>
    </div>
    """
  end

  def variations do
    for id <- PasswordResetScenarios.variation_ids() do
      %Variation{id: id, attributes: PasswordResetScenarios.flow(id)}
    end
  end

  def render_screen(assigns), do: PasswordResetScenarios.screen(assigns)

  def function, do: &__MODULE__.render_screen/1
end
