defmodule Mix.Tasks.Mailglass.Absence do
  use Boundary, classify_to: Mailglass

  @shortdoc "Read a tenant's delivery-absence verdict as an exit code or JSON"

  @moduledoc since: "2.9.0"
  @moduledoc """
  Read one tenant's delivery-absence verdict once and report it as an exit
  status or as JSON, for a host's cron entry, CI job or release script.

  ## Usage

      mix mailglass.absence --tenant acme
      mix mailglass.absence --tenant acme --window 72h --format json
      mix mailglass.absence --tenant acme --as-of 2026-06-15T12:00:00Z

  ## Options

    * `--tenant` - the tenant id to read. Required. One tenant per run; there
      is no all-tenants mode.
    * `--window` - the lookback in which unconfirmed deliveries are judged,
      as `<n>h` or `<n>d` (default 168 hours). The value must be greater than
      48h: the unconfirmed-after threshold is 24h, so a shorter window would
      judge nothing. The valid range is 49h to 168h; larger values are capped
      at 168 and the output shows the capped value.
    * `--format` - `text` (default) or `json`.
    * `--as-of` - read as of an ISO 8601 instant that carries a UTC offset,
      for example `2026-06-15T12:00:00Z`.

  ## Exit codes

  The exit status comes from `Mailglass.Operator.DeliveryAbsence.exit_code/1`:

    * `0` - `:confirmed_flowing` or `:quiet`
    * `1` - `:stalled` or `:silent`
    * `2` - `:unconfirmable`, `:insufficient_data` or `:unavailable`

  `:unavailable` is never 0. Misuse (a missing tenant, an unknown or repeated
  flag, a malformed window, format or instant) raises and exits non-zero
  without reading anything; a finding is never raised, it is an exit code.

  ## Output

  With `--format json` the task prints one JSON object on a single line, the
  last line of stdout, with the keys `as_of`, `evidence`, `exit_code`,
  `positive`, `reason`, `schema`, `tenant_id`, `verdict` and `window` sorted
  at every level. Compile or boot output can also reach stdout, so run
  `mix compile` first in CI or take the last line. The shape is documented in
  the stability guide. The text format is for humans and is not a stable
  contract.

  ## Releases

  This task needs Mix. A release host should call
  `Mailglass.Operator.DeliveryAbsence.verdict/2` and `exit_code/1` from
  `bin/<app> eval`.

  mailglass sends no alert itself. Wire the exit status or the opt-in
  telemetry event to your own alerting; see the `delivery-absence-alerting`
  guide.
  """

  use Mix.Task

  alias Mailglass.Operator.DeliveryAbsence
  alias Mailglass.Operator.DeliveryAbsence.Verdict

  @schema 1
  @min_window_hours 49
  @max_window_hours 168
  @flags [:tenant, :window, :format, :as_of]

  # run/1 ends with `exit({:shutdown, code})` for every non-zero verdict.
  @dialyzer {:nowarn_function, run: 1}
  @impl Mix.Task
  def run(argv) do
    parsed =
      case parse_args(argv) do
        {:ok, parsed} -> parsed
        {:error, message} -> Mix.raise(message)
      end

    Mix.Task.run("app.start")

    filters =
      %{tenant_id: parsed.tenant}
      |> maybe_put(:as_of, parsed.as_of)

    opts = if parsed.window_hours, do: [stall_lookback_hours: parsed.window_hours], else: []

    result = DeliveryAbsence.verdict(filters, opts)
    code = DeliveryAbsence.exit_code(result.verdict)

    case parsed.format do
      :json -> Mix.shell().info(render_json(result, code, parsed.tenant))
      :text -> Mix.shell().info(render_text(result, code, parsed))
    end

    if code == 0, do: :ok, else: exit({:shutdown, code})
  end

  @type parsed_args :: %{
          tenant: binary(),
          window_hours: nil | pos_integer(),
          window_raw: term(),
          format: :json | :text,
          as_of: nil | DateTime.t()
        }

  @doc false
  @spec parse_args([binary()]) :: {:ok, parsed_args()} | {:error, binary()}
  def parse_args(argv) do
    {parsed, rest, invalid} =
      OptionParser.parse(argv,
        strict: [
          tenant: [:string, :keep],
          window: [:string, :keep],
          format: [:string, :keep],
          as_of: [:string, :keep]
        ]
      )

    with :ok <- check_shape(rest, invalid),
         :ok <- check_duplicates(parsed),
         {:ok, tenant} <- fetch_tenant(parsed),
         {:ok, format} <- parse_format(Keyword.get(parsed, :format)),
         {:ok, window_hours} <- parse_optional_window(Keyword.get(parsed, :window)),
         {:ok, as_of} <- parse_as_of(Keyword.get(parsed, :as_of)) do
      {:ok,
       %{
         tenant: tenant,
         window_hours: window_hours,
         window_raw: Keyword.get(parsed, :window),
         format: format,
         as_of: as_of
       }}
    end
  end

  @doc false
  @spec parse_window(binary()) :: {:ok, pos_integer()} | {:error, binary()}
  def parse_window(value) when is_binary(value) do
    case Regex.run(~r/\A([1-9][0-9]*)(h|d)\z/, value) do
      [_, n, unit] ->
        hours = String.to_integer(n) * if(unit == "d", do: 24, else: 1)

        if hours >= @min_window_hours do
          {:ok, hours}
        else
          {:error,
           "mailglass absence blocked: --window must be greater than 48h " <>
             "(got #{value}); the unconfirmed-after threshold is 24h, so a shorter window judges nothing"}
        end

      _ ->
        {:error,
         "mailglass absence blocked: --window #{inspect(value)} is not valid; " <>
           "use <n>h or <n>d, for example 72h or 3d"}
    end
  end

  defp check_shape(rest, invalid) do
    cond do
      rest != [] ->
        {:error,
         "mailglass absence blocked: unexpected positional arguments #{Enum.join(rest, " ")}"}

      invalid != [] ->
        flags = Enum.map_join(invalid, ", ", fn {key, _value} -> key end)
        {:error, "mailglass absence blocked: unknown or incomplete option(s) #{flags}"}

      true ->
        :ok
    end
  end

  defp check_duplicates(parsed) do
    case Enum.find(@flags, fn key -> length(Keyword.get_values(parsed, key)) > 1 end) do
      nil ->
        :ok

      key ->
        {:error, "mailglass absence blocked: --#{flag_name(key)} was given more than once"}
    end
  end

  defp flag_name(:as_of), do: "as-of"
  defp flag_name(key), do: Atom.to_string(key)

  defp fetch_tenant(parsed) do
    case Keyword.get(parsed, :tenant) do
      nil ->
        {:error, "mailglass absence blocked: --tenant is required"}

      value ->
        if String.trim(value) == "",
          do: {:error, "mailglass absence blocked: --tenant must not be blank"},
          else: {:ok, value}
    end
  end

  defp parse_format(nil), do: {:ok, :text}
  defp parse_format("text"), do: {:ok, :text}
  defp parse_format("json"), do: {:ok, :json}

  defp parse_format(other),
    do: {:error, "mailglass absence blocked: --format must be text or json, got #{inspect(other)}"}

  defp parse_optional_window(nil), do: {:ok, nil}
  defp parse_optional_window(value), do: parse_window(value)

  defp parse_as_of(nil), do: {:ok, nil}

  defp parse_as_of(value) do
    case DateTime.from_iso8601(value) do
      {:ok, datetime, _offset} ->
        {:ok, DateTime.shift_zone!(datetime, "Etc/UTC")}

      {:error, :missing_offset} ->
        {:error,
         "mailglass absence blocked: --as-of needs a UTC offset, for example 2026-06-15T12:00:00Z"}

      {:error, _reason} ->
        {:error,
         "mailglass absence blocked: --as-of #{inspect(value)} is not an ISO 8601 instant, " <>
           "for example 2026-06-15T12:00:00Z"}
    end
  end

  defp maybe_put(map, _key, nil), do: map
  defp maybe_put(map, key, value), do: Map.put(map, key, value)

  # ------------------------------------------------------------------
  # JSON
  # ------------------------------------------------------------------

  defp render_json(result, code, tenant) do
    %{
      schema: @schema,
      tenant_id: tenant,
      as_of: result.as_of,
      verdict: result.verdict,
      reason: result.reason,
      exit_code: code,
      positive: result.verdict in Verdict.positive(),
      window: result.window,
      evidence: result.evidence
    }
    |> sorted()
    |> Jason.encode!()
  end

  defp sorted(%{__struct__: _} = struct), do: struct

  defp sorted(map) when is_map(map) do
    map
    |> Enum.map(fn {key, value} -> {to_string(key), sorted(value)} end)
    |> Enum.sort_by(&elem(&1, 0))
    |> Jason.OrderedObject.new()
  end

  defp sorted(list) when is_list(list), do: Enum.map(list, &sorted/1)
  defp sorted(other), do: other

  # ------------------------------------------------------------------
  # Text
  # ------------------------------------------------------------------

  defp render_text(result, code, parsed) do
    used = result.window.stall_lookback_hours
    capped? = parsed.window_hours != nil and parsed.window_hours > used

    window_line =
      "window: #{used} hours" <>
        if(capped?,
          do: " (capped at #{@max_window_hours} hours; you asked for #{parsed.window_hours})",
          else: ""
        )

    evidence =
      result.evidence
      |> Enum.sort_by(fn {key, _} -> to_string(key) end)
      |> Enum.map_join(" ", fn {key, value} -> "#{key}=#{inspect_value(value)}" end)

    Enum.join(
      [
        "mailglass delivery absence",
        "tenant: #{parsed.tenant}",
        "as of: #{DateTime.to_iso8601(result.as_of)}",
        window_line,
        "verdict: #{result.verdict} (#{result.reason})",
        "exit code: #{code}",
        reading(result.verdict),
        "evidence: #{evidence}"
      ],
      "\n"
    )
  end

  defp inspect_value(%Date{} = date), do: Date.to_iso8601(date)
  defp inspect_value(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
  defp inspect_value(value) when is_atom(value) or is_number(value), do: to_string(value)
  defp inspect_value(value), do: inspect(value)

  defp reading(:confirmed_flowing),
    do: "Reading: confirmed flowing. Recent deliveries are being confirmed by the provider."

  defp reading(:quiet),
    do: "Reading: not a confirmed-flowing result. Sending has paused within its usual rhythm."

  defp reading(:stalled),
    do:
      "Reading: not a confirmed-flowing result. Deliveries are dispatched but confirmations have stopped."

  defp reading(:silent),
    do: "Reading: not a confirmed-flowing result. No dispatches for longer than usual."

  defp reading(:unconfirmable),
    do:
      "Reading: not a confirmed-flowing result. mailglass cannot tell, because no delivery has been confirmed in the horizon."

  defp reading(:insufficient_data),
    do:
      "Reading: not a confirmed-flowing result. mailglass cannot tell, because there is too little history."

  defp reading(:unavailable),
    do: "Reading: not a confirmed-flowing result. mailglass cannot tell, because reads failed."

  defp reading(_other),
    do: "Reading: not a confirmed-flowing result. mailglass cannot tell."
end
