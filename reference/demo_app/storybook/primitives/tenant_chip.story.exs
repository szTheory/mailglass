defmodule Storybook.Primitives.TenantChip do
  @moduledoc false
  # Read-only tenant context chip. Theme-sensitive (border + base-content tone).
  # Template-level data-theme bridge per PROJECT D-08. Covers the gallery's
  # chip states: with-tenant / no-tenant / long-tenant / non-ascii-tenant.
  use PhoenixStorybook.Story, :component

  defoverridable doc: 0

  def doc do
    %PhoenixStorybook.Stories.Doc{
      header: "<p>A read-only label naming the Account you are looking at.</p>"
    }
  end

  def function, do: &MailglassAdmin.Components.tenant_chip/1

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

  # A chip in a narrow space, where a long id has to be cut short.
  @narrow_template """
  <div data-theme="mailglass-light" class="mg-admin-root bg-base-100 text-base-content p-md" style="width: 18rem; max-width: 100%">
    <.psb-variation/>
  </div>
  """

  def variations do
    [
      %Variation{
        id: :with_tenant_light,
        description: "Account selected, light",
        note: "The chip shows the Account id.",
        attributes: %{tenant: "northstar"}
      },
      %Variation{
        id: :with_tenant_dark,
        description: "Account selected, dark",
        note: "The same chip in the dark theme.",
        template: @dark_template,
        attributes: %{tenant: "northstar"}
      },
      %Variation{
        id: :no_tenant_light,
        description: "No Account, light",
        note: "The chip says that no Account is selected.",
        attributes: %{tenant: nil}
      },
      %Variation{
        id: :no_tenant_dark,
        description: "No Account, dark",
        note: "The same chip in the dark theme.",
        template: @dark_template,
        attributes: %{tenant: nil}
      },
      %Variation{
        id: :long_tenant,
        description: "A long Account id",
        note: "In a narrow space the id is cut short, and hovering shows all of it.",
        template: @narrow_template,
        attributes: %{tenant: "fjordline-faergegodstransport-sonderjylland"}
      },
      %Variation{
        id: :non_ascii_tenant,
        description: "An id with accented letters",
        note: "Accented letters appear as written.",
        attributes: %{tenant: "bäckerei-müller-köln"}
      }
    ]
  end
end
