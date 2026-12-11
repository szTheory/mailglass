# Delivery absence alerting

The delivery-absence verdict answers one question for one tenant: are the
deliveries mailglass dispatched being confirmed downstream? This guide shows
three ways to wire that answer to your own alerting. All three recipes are
host-owned wiring; none of them runs inside mailglass.

## What mailglass does and does not do

mailglass sends no alert itself.

mailglass ships no notifier, scheduler or alert sender.

You choose when the check runs (your cron, your CI, Oban or Quantum) and where
the result goes (your pager, chat or ticket queue). The check is a read: it
never writes, and it needs one tenant id per call. There is no all-tenants
mode, so a host with many tenants loops over its own tenant ids.

## Exit codes

`mix mailglass.absence` and `Mailglass.Operator.DeliveryAbsence.exit_code/1`
map each verdict to the same exit code:

| Verdict | Exit code | Meaning for alerting |
|---------|-----------|----------------------|
| `:confirmed_flowing` | 0 | Dispatched deliveries are being confirmed. |
| `:quiet` | 0 | The tenant is not sending; nothing to act on. |
| `:stalled` | 1 | Dispatches happen but confirmations stopped. Page. |
| `:silent` | 1 | The tenant stopped sending for longer than its own pattern explains. Page. |
| `:unconfirmable` | 2 | No delivered event has been observed; mailglass cannot judge. Investigate. |
| `:insufficient_data` | 2 | Too little history to judge. Investigate or wait. |
| `:unavailable` | 2 | The read failed, so there is no reading. Investigate the pipeline. |

Only `:confirmed_flowing` is positive. `:quiet` exits 0 because there is
nothing to act on, but it is not a healthy reading and is never shown as one.
`:unavailable` is never 0, because a failed read must not look like success. A
verdict added in a future release that your code does not know yet exits 2.

## Recipe 1: exit code from cron or CI

Run the task once per tenant and decide on the exit status. Run `mix compile`
first so compiler output does not precede the result, and capture the status
instead of letting `set -e` hide it:

```bash
#!/usr/bin/env bash
TENANT="acme"

mix compile --quiet
OUTPUT=$(mix mailglass.absence --tenant "$TENANT" --format json)
STATUS=$?

# The JSON object is the last line of stdout.
RESULT=$(printf '%s\n' "$OUTPUT" | tail -n 1)

case "$STATUS" in
  0) ;;                                                   # nothing to do
  1) my_pager trigger "delivery absence: $RESULT" ;;      # stalled or silent
  *) my_ticket open "delivery absence needs a look: $RESULT" ;;
esac
```

`--window` sets the lookback as `<n>h` or `<n>d`. The value must be greater
than 48h, because the unconfirmed-after threshold is 24h and a shorter window
would judge nothing, so the valid range is 49h to 168h; larger values are
capped at 168 hours. `--as-of` reads as of an ISO 8601 instant that carries a
UTC offset, which is useful for replaying a past incident.

A release host does not have Mix. Call the same functions from
`bin/my_app eval` and halt with the code:

```elixir
defmodule MyApp.Release do
  def absence_check(tenant_id) do
    result = Mailglass.Operator.DeliveryAbsence.verdict(%{tenant_id: tenant_id})
    code = Mailglass.Operator.DeliveryAbsence.exit_code(result.verdict)
    IO.puts("delivery absence #{tenant_id}: #{result.verdict}")
    System.halt(code)
  end
end
```

## Recipe 2: a scheduled job that calls verdict/2

A host Oban worker (a Quantum job or any other scheduler runs the same
function body) loops over your own tenant ids, reads each verdict with
`telemetry: true` and hands non-zero exit codes to a function you own:

```elixir
defmodule MyApp.Workers.AbsenceCheck do
  use Oban.Worker, queue: :default, max_attempts: 1

  alias Mailglass.Operator.DeliveryAbsence

  @impl Oban.Worker
  def perform(_job) do
    for tenant_id <- MyApp.Tenants.all_ids() do
      result = DeliveryAbsence.verdict(%{tenant_id: tenant_id}, telemetry: true)

      case DeliveryAbsence.exit_code(result.verdict) do
        0 -> :ok
        code -> MyApp.Alerts.raise(tenant_id, result.verdict, code)
      end
    end

    :ok
  end
end
```

`telemetry: true` adds one bounded read per call and emits the event described
in recipe 3. The library never schedules this for you; the schedule lives in
your Oban cron configuration or your scheduler.

## Recipe 3: a telemetry handler that routes to your pager

If a job already calls `verdict/2` with `telemetry: true`, a handler on the
event keeps the routing in one place:

```elixir
:telemetry.attach(
  "my-app-delivery-absence",
  [:mailglass, :delivery, :absence, :stop],
  fn _event, _measurements, metadata, _config ->
    case metadata.verdict do
      verdict when verdict in [:stalled, :silent] ->
        MyApp.Pager.trigger(metadata.tenant_id, verdict)

      verdict when verdict in [:unconfirmable, :insufficient_data] ->
        MyApp.Tickets.open(metadata.tenant_id, verdict)

      :unavailable ->
        MyApp.Alerts.pipeline_problem(metadata.tenant_id)

      other ->
        code = Mailglass.Operator.DeliveryAbsence.exit_code(other)
        MyApp.Tickets.open(metadata.tenant_id, other, exit_code: code)
    end
  end,
  nil
)
```

The final clause catches a verdict added in a future release and uses
`exit_code/1`, so your routing shares the library's mapping instead of keeping
its own copy.

The event carries only the tenant id, the verdict, the reason, counts and ages;
it carries no recipient data. On `:unavailable` the counts are 0, so route on
the verdict and never on the counts. To avoid paging on every run, alert on a
change of verdict rather than on each reading.

## Reading each verdict

- `:confirmed_flowing`: confirmations are arriving. No action.
- `:quiet`: the tenant is not sending, so there is nothing to confirm. No
  action, and not a statement that delivery works.
- `:stalled`: the tenant is still dispatching, but dispatched deliveries are
  going unconfirmed. Check the provider status and your webhook endpoint.
- `:silent`: the tenant stopped sending for longer than its own pattern
  explains. Check whether the sending application is running.
- `:unconfirmable`: the tenant is sending, but no delivered event has been
  observed in 30 days. The likely cause is that delivered events are not
  enabled at the provider, which mailglass cannot see. See "Delivered events
  must be enabled" in [webhooks.md](./webhooks.md).
- `:insufficient_data`: there is too little history to judge. Low-volume tenants
  legitimately read this way.
- `:unavailable`: the read failed. Treat it as a problem with the alerting
  pipeline, not as a finding about the tenant.

## What this guide does not promise

- No notifier, no scheduler, no retry or escalation. Those are yours.
- No provider-side truth beyond the facts mailglass persisted.
- No judgement on quiet or unavailable readings: neither is a healthy reading.

Related reading: [telemetry.md](./telemetry.md), [webhooks.md](./webhooks.md)
and the `guides/operator-incident-support.md` runbook in the repository. The exact
shapes are in the `docs/api_stability.md` sections "Absence CLI Contract" and
"Absence Telemetry Contract".
