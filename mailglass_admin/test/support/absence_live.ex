defmodule MailglassAdmin.TestSupport.AbsenceLive do
  @moduledoc false

  alias Mailglass.Outbound.Delivery
  alias MailglassAdmin.TestRepo

  @tenant_id "test-tenant"
  @base_path "/ops/mail"

  def tenant_id, do: @tenant_id

  def operator_path(params) do
    @base_path <> "?" <> URI.encode_query(params)
  end

  def operator_conn(conn, session \\ %{}) do
    now = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    base = %{
      "current_user_id" => "operator-1",
      "tenant_id" => @tenant_id,
      "auth_method" => "password",
      "recent_auth_at" => now
    }

    conn
    |> Plug.Test.init_test_session(Map.merge(base, session))
    |> Plug.Conn.fetch_session()
    |> Plug.Conn.configure_session(renew: false)
  end

  def insert_delivery!(attrs) do
    defaults = %{
      tenant_id: @tenant_id,
      mailable: "Mailglass.Example.OperatorMailer",
      stream: :transactional,
      recipient: "operator@example.com",
      provider: "postmark",
      provider_message_id: "pm_absence_#{System.unique_integer([:positive])}",
      status: :sent,
      last_event_type: :sent,
      last_event_at: DateTime.add(DateTime.utc_now(), -1, :hour),
      metadata: %{}
    }

    {inserted_at, attrs} = Map.pop(Map.new(attrs), :inserted_at)

    row =
      attrs
      |> then(&Map.merge(defaults, &1))
      |> Delivery.changeset()
      |> TestRepo.insert!()

    if inserted_at do
      import Ecto.Query

      TestRepo.update_all(from(d in Delivery, where: d.id == ^row.id),
        set: [inserted_at: inserted_at]
      )

      %{row | inserted_at: inserted_at}
    else
      row
    end
  end
end
