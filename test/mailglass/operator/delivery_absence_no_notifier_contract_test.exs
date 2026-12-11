defmodule Mailglass.Operator.DeliveryAbsenceNoNotifierContractTest do
  @moduledoc """
  Machine-checked prohibition: the delivery-absence code is a read. It runs no
  job, timer, process, HTTP client or mailer, so mailglass cannot grow a
  notifier unnoticed. The scan is over the AST, so words in docs strings and
  comments never trip it.
  """
  use ExUnit.Case, async: true

  @banned_first_segments ~w(Oban Swoosh GenServer Supervisor DynamicSupervisor Agent Req Finch Tesla HTTPoison Mint)a
  @banned_mailglass_prefixes ~w(Adapter Adapters Mailable Message)a
  @process_calls ~w(send_after sleep)a
  @task_calls ~w(async async_stream start start_link)a
  @erlang_calls ~w(send_after start_timer)a
  @erlang_modules ~w(timer httpc gen_tcp ssl)a
  @mailglass_sends ~w(deliver deliver! deliver_later deliver_many)a

  # ------------------------------------------------------------------
  # Scanner: pure function over a source string returning violations.
  # ------------------------------------------------------------------

  defp violations(source) do
    {:ok, ast} = Code.string_to_quoted(source)

    {_ast, acc} =
      Macro.prewalk(ast, [], fn node, acc ->
        {node, node_violations(node) ++ acc}
      end)

    Enum.reverse(acc)
  end

  defp node_violations({:__aliases__, _, [first | _] = segments}) when is_atom(first) do
    case segments do
      [first | _] when first in @banned_first_segments ->
        [{:alias, Module.concat(segments)}]

      [:Mailglass, prefix | _] when prefix in @banned_mailglass_prefixes ->
        [{:alias, Module.concat(segments)}]

      [:Mailglass, :Outbound] ->
        [{:alias, Mailglass.Outbound}]

      [:Mailglass, :Outbound, :Delivery | _] ->
        []

      [:Mailglass, :Outbound, _ | _] ->
        [{:alias, Module.concat(segments)}]

      _ ->
        []
    end
  end

  defp node_violations({{:., _, [{:__aliases__, _, [:Process]}, fun]}, _, _})
       when fun in @process_calls,
       do: [{:call, {Process, fun}}]

  defp node_violations({{:., _, [{:__aliases__, _, [:Task]}, fun]}, _, _})
       when fun in @task_calls,
       do: [{:call, {Task, fun}}]

  defp node_violations({{:., _, [mod, fun]}, _, _}) when mod in @erlang_modules and is_atom(fun),
    do: [{:call, {mod, fun}}]

  defp node_violations({{:., _, [:erlang, fun]}, _, _}) when fun in @erlang_calls,
    do: [{:call, {:erlang, fun}}]

  defp node_violations({{:., _, [{:__aliases__, _, [:Mailglass]}, fun]}, _, _})
       when fun in @mailglass_sends,
       do: [{:call, {Mailglass, fun}}]

  defp node_violations(_), do: []

  # ------------------------------------------------------------------
  # Oban cross-check: no worker module may reference DeliveryAbsence.
  # ------------------------------------------------------------------

  defp worker_violations(source) do
    {:ok, ast} = Code.string_to_quoted(source)

    {_ast, acc} =
      Macro.prewalk(ast, [], fn
        {:defmodule, _, [{:__aliases__, _, name}, [do: body]]} = node, acc ->
          if worker?(body) and references_verdict?(body) do
            {node, [{:worker_references_verdict, Module.concat(name)} | acc]}
          else
            {node, acc}
          end

        node, acc ->
          {node, acc}
      end)

    Enum.reverse(acc)
  end

  defp worker?(body), do: any_node?(body, &worker_marker?/1)

  defp worker_marker?({:use, _, [{:__aliases__, _, [:Oban, :Worker]} | _]}), do: true
  defp worker_marker?({:@, _, [{:behaviour, _, [{:__aliases__, _, [:Oban, :Worker]}]}]}), do: true
  defp worker_marker?(_), do: false

  defp references_verdict?(body) do
    any_node?(body, fn
      {:__aliases__, _, segments} -> :DeliveryAbsence in segments
      _ -> false
    end)
  end

  defp any_node?(ast, predicate) do
    {_ast, found} =
      Macro.prewalk(ast, false, fn node, found -> {node, found or predicate.(node)} end)

    found
  end

  # ------------------------------------------------------------------
  # Files under scan.
  # ------------------------------------------------------------------

  defp root, do: Path.expand("../../..", __DIR__)

  defp scan_files do
    [
      Path.join(root(), "lib/mailglass/operator/delivery_absence.ex"),
      Path.join(root(), "lib/mix/tasks/mailglass.absence.ex")
      | Path.wildcard(Path.join(root(), "lib/mailglass/operator/delivery_absence/**/*.ex"))
    ]
  end

  describe "the absence code is a read, not a notifier" do
    test "the scan covers the module, its submodules and the task, so an empty glob cannot pass" do
      files = Enum.map(scan_files(), &Path.relative_to(&1, root()))

      assert "lib/mailglass/operator/delivery_absence.ex" in files
      assert "lib/mailglass/operator/delivery_absence/verdict.ex" in files
      assert "lib/mix/tasks/mailglass.absence.ex" in files
      assert Enum.all?(scan_files(), &File.exists?/1)
    end

    test "the real files have zero violations, including the Delivery schema alias" do
      for path <- scan_files() do
        assert violations(File.read!(path)) == [], "notifier machinery in #{path}"
      end

      source = File.read!(Path.join(root(), "lib/mailglass/operator/delivery_absence.ex"))
      assert source =~ "alias Mailglass.Outbound.Delivery"
    end

    test "no Oban worker module under lib/ references the verdict" do
      files = Path.wildcard(Path.join(root(), "lib/**/*.ex"))
      assert files != []

      for path <- files do
        assert worker_violations(File.read!(path)) == [], "worker references verdict: #{path}"
      end

      # Files that mention both Oban.Worker and DeliveryAbsence without a
      # worker referencing the verdict are not violations.
      for rel <- ["lib/mailglass.ex", "lib/mailglass/outbound.ex"] do
        source = File.read!(Path.join(root(), rel))
        assert source =~ "Oban.Worker"
        assert worker_violations(source) == []
      end
    end

    test "the Application supervision tree has no absence child" do
      source = File.read!(Path.join(root(), "lib/mailglass/application.ex"))
      refute source =~ "DeliveryAbsence"
      refute source =~ "mailglass.absence"
    end
  end

  describe "teeth" do
    test "the scanner flags each forbidden construct" do
      forbidden = [
        {"Oban.insert", "defmodule A do\n def f, do: Oban.insert(%{})\nend"},
        {"use GenServer", "defmodule A do\n use GenServer\nend"},
        {"Process.send_after",
         "defmodule A do\n def f, do: Process.send_after(self(), :t, 1)\nend"},
        {":timer.send_interval", "defmodule A do\n def f, do: :timer.send_interval(1, :t)\nend"},
        {"Task.async", "defmodule A do\n def f, do: Task.async(fn -> 1 end)\nend"},
        {"Swoosh.Mailer.deliver", "defmodule A do\n def f(m), do: Swoosh.Mailer.deliver(m)\nend"},
        {"Mailglass.Outbound.send",
         "defmodule A do\n def f(m), do: Mailglass.Outbound.send(m)\nend"},
        {"alias Mailglass.Outbound then Outbound.send",
         "defmodule A do\n alias Mailglass.Outbound\n def f(m), do: Outbound.send(m)\nend"},
        {"alias Mailglass.Outbound.Worker",
         "defmodule A do\n alias Mailglass.Outbound.Worker\n def f, do: Worker\nend"},
        {"Mailglass.deliver", "defmodule A do\n def f(m), do: Mailglass.deliver(m)\nend"},
        {"Req.post", "defmodule A do\n def f, do: Req.post(\"https://example.test\")\nend"},
        {":erlang.send_after",
         "defmodule A do\n def f, do: :erlang.send_after(1, self(), :t)\nend"},
        {"Mailglass.Adapters.Fake", "defmodule A do\n alias Mailglass.Adapters.Fake\nend"}
      ]

      for {label, source} <- forbidden do
        assert violations(source) != [], "not flagged: #{label}"
      end
    end

    test "the scanner passes a read of the verdict and the Delivery schema alias" do
      reads = """
      defmodule A do
        alias Mailglass.Operator.DeliveryAbsence

        def run(tenant) do
          result = DeliveryAbsence.verdict(%{tenant_id: tenant})
          exit({:shutdown, DeliveryAbsence.exit_code(result.verdict)})
        end
      end
      """

      schema = """
      defmodule B do
        import Ecto.Query
        alias Mailglass.Outbound.Delivery

        def q(tenant), do: from(d in Delivery, where: d.tenant_id == ^tenant)
      end
      """

      assert violations(reads) == []
      assert violations(schema) == []
    end

    test "words in docs strings are not code" do
      source = """
      defmodule A do
        @moduledoc "Never calls Oban.insert, Process.send_after or Mailglass.deliver."
        def f, do: :ok
      end
      """

      assert violations(source) == []
    end

    test "the Oban cross-check flags a worker that references the verdict, and passes a non-worker" do
      use_worker = """
      defmodule W do
        use Oban.Worker
        def perform(_), do: Mailglass.Operator.DeliveryAbsence.verdict(%{tenant_id: "t"})
      end
      """

      behaviour_worker = """
      defmodule W do
        @behaviour Oban.Worker
        alias Mailglass.Operator.DeliveryAbsence
        def perform(_), do: DeliveryAbsence.verdict(%{tenant_id: "t"})
      end
      """

      non_worker = """
      defmodule Facade do
        def oban?, do: Code.ensure_loaded?(Oban.Worker)
        defdelegate verdict(a, b), to: Mailglass.Operator.DeliveryAbsence
      end
      """

      assert worker_violations(use_worker) != []
      assert worker_violations(behaviour_worker) != []
      assert worker_violations(non_worker) == []
    end
  end
end
