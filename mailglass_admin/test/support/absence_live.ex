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

  @doc """
  Seeds a real flowing history for the Account: twelve sent-and-delivered rows
  at 2, 10, 18, ... hours back (each delivered five seconds after dispatch) and
  one row eight days back. Rows are placed relative to the current time, never on
  a calendar grid, so the verdict does not depend on the time of day.
  """
  def seed_flowing!(tenant_id \\ @tenant_id) do
    now = DateTime.utc_now()

    for hours <- Enum.map(0..11, &(2 + &1 * 8)) ++ [8 * 24] do
      dispatched = DateTime.add(now, -hours, :hour)
      delivered = DateTime.add(dispatched, 5, :second)

      insert_delivery!(
        tenant_id: tenant_id,
        status: :sent,
        last_event_type: :delivered,
        dispatched_at: dispatched,
        delivered_at: delivered,
        last_event_at: delivered,
        inserted_at: dispatched
      )
    end

    :ok
  end

  def flowing_verdict do
    %{
      verdict: :confirmed_flowing,
      reason: :confirmations_current,
      evidence: %{},
      as_of: DateTime.utc_now(),
      window: %{}
    }
  end

  def insufficient_verdict do
    %{
      verdict: :insufficient_data,
      reason: :below_dispatch_floor,
      evidence: %{},
      as_of: DateTime.utc_now(),
      window: %{}
    }
  end

  def unavailable_verdict do
    %{verdict: :unavailable, reason: :read_failed, evidence: %{}, as_of: nil, window: %{}}
  end

  @doc "A `read_tenant`-shaped result with the given stuck-queued count."
  def queue_result(count) do
    %{
      tenant_id: @tenant_id,
      as_of: DateTime.utc_now(),
      window: %{lookback_hours: 168, unconfirmed_after_hours: 24, queued_lookback_hours: 720},
      dispatched_unconfirmed: %{count: 0},
      stuck_queued: %{count: count}
    }
  end

  @doc "Verdict reader that reports every call to `test_pid` and returns `result`."
  def recording_reader(test_pid, result) do
    fn filters, opts ->
      send(test_pid, {:absence_read, filters, opts})
      result
    end
  end

  @doc "Queue reader that reports every call to `test_pid` and returns `result`."
  def recording_queue_reader(test_pid, result) do
    fn filters ->
      send(test_pid, {:absence_queue_read, filters})
      result
    end
  end

  @doc "Reader that announces itself, waits for `:release`, then returns `result`."
  def blocking_reader(test_pid, kind, result) do
    fn _filters, _opts -> block_then(test_pid, kind, result) end
  end

  def blocking_queue_reader(test_pid, kind, result) do
    fn _filters -> block_then(test_pid, kind, result) end
  end

  defp block_then(test_pid, kind, result) do
    send(test_pid, {:blocked, kind, self()})

    receive do
      :release -> result
    after
      5_000 -> result
    end
  end

  @doc """
  The five verdict-read failure shapes as `name: {reader, opts}`. The timeout
  case arms a 50 ms outer timeout.
  """
  def failure_readers do
    [
      raised: {fn _filters, _opts -> raise "synthetic absence read failure" end, []},
      exited: {fn _filters, _opts -> exit(:synthetic_absence_exit) end, []},
      malformed: {fn _filters, _opts -> :nope end, []},
      unavailable: {fn _filters, _opts -> unavailable_verdict() end, []},
      timed_out: {fn _filters, _opts -> Process.sleep(2_000) end, [timeout_ms: 50]}
    ]
  end

  @doc """
  The five queue-read failure shapes as `name: {queue_reader, opts}`, to be armed
  beside a flowing verdict.
  """
  def queue_failure_readers do
    [
      raised: {fn _filters -> raise "synthetic queue read failure" end, []},
      exited: {fn _filters -> exit(:synthetic_queue_exit) end, []},
      malformed: {fn _filters -> :nope end, []},
      missing_count: {fn _filters -> %{tenant_id: @tenant_id} end, []},
      timed_out: {fn _filters -> Process.sleep(2_000) end, [timeout_ms: 50]}
    ]
  end
end
