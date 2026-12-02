defmodule MailglassAdmin.TestSupport.InboundTestMailbox do
  @moduledoc false
  # Minimal inbound mailbox so the test inbound router below can declare routes.
  # Only loaded in :test, where mailglass_inbound is present via the path dep.
  @behaviour MailglassInbound.Mailbox

  @impl true
  def process(_message), do: :accept
end

defmodule MyApp.Mailboxes.SupportMailbox do
  @moduledoc false
  use Boundary, top_level?: true, check: [in: false, out: false]

  # Matches the mailbox identity used by InboundFixtures. Replay resolves the
  # stored mailbox string back to a loaded module, so this fixture mailbox must
  # exist even though the route-reflection tests use InboundTestMailbox below.
  @behaviour MailglassInbound.Mailbox

  @impl true
  def process(_message), do: :accept
end

for mailbox <- [Northstar.Mailboxes.SupportMailbox, Fjordline.Mailboxes.SupportMailbox] do
  defmodule mailbox do
    @moduledoc false
    use Boundary, top_level?: true, check: [in: false, out: false]

    # The mailbox identities the shared inbound quick-view scenarios record, so the
    # projection tests can persist the same facts the stories show.
    @behaviour MailglassInbound.Mailbox

    @impl true
    def process(_message), do: :accept
  end
end

defmodule MailglassAdmin.TestSupport.InboundTestRouter do
  @moduledoc false
  # Synthetic adopter inbound router threaded into the operator dashboard via the
  # `:inbound_router` opt (CONTEXT D-48-07). Declares one route of each matcher
  # kind (recipient / subject / header) so Wave 2's routing-trace card has real
  # routes to reflect through `__mailglass_inbound_routes__/0`. Loaded only in
  # :test, where mailglass_inbound is present via the path dep.
  use MailglassInbound.Router

  alias MailglassAdmin.TestSupport.InboundTestMailbox

  route(InboundTestMailbox, recipient: "support@example.com")
  route(InboundTestMailbox, subject: ~r/^\[billing\]/)
  route(InboundTestMailbox, headers: [{"x-priority", "high"}])
end
