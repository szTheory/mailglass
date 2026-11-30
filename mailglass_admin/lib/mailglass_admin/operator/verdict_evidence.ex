defmodule MailglassAdmin.Operator.VerdictEvidence do
  @moduledoc false

  # Turns the two record reads a verdict may use into the evidence
  # MailglassAdmin.Copy.delivery_verdict/2 accepts. Quick view and Full detail both
  # call it, so one read state cannot mean different things on the two screens.
  #
  # :not_loaded means the caller made no read. A read that failed is :read_failed, never
  # an empty history or a missing entry, so the verdict cannot say "no reason was
  # recorded" about something it did not read.

  @doc """
  The verdict evidence for one record: the timeline read (state and events) and the
  suppression read (state and the matching entry).
  """
  @spec from_reads(atom(), list(), atom(), map() | nil) :: %{events: term(), suppression: term()}
  def from_reads(timeline_state, timeline_events, suppression_read_state, suppression_state) do
    %{
      events: events(timeline_state, timeline_events),
      suppression: suppression(suppression_read_state, suppression_state)
    }
  end

  defp events(:not_loaded, _events), do: :not_loaded
  defp events(:ready, events) when is_list(events), do: events
  defp events(_state, _events), do: :read_failed

  defp suppression(:not_loaded, _state), do: :not_loaded

  defp suppression(read_state, %{} = state)
       when read_state in [:ready, :stale] and map_size(state) > 0,
       do: %{reason: Map.get(state, :reason), stale?: read_state == :stale}

  # The read succeeded and no entry matches: an entry that expired or was removed. That
  # is the absence of an entry, not an entry with no reason (an entry always has one).
  defp suppression(:ready, _state), do: :no_entry
  defp suppression(_read_state, _state), do: :read_failed
end
