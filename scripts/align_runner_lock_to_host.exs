# Align the repo-head runner's mix.lock with the disposable host's resolved
# Hex versions, for every package both lockfiles contain.
#
# Why: the published-version trust journey runs the repo-head runner (release
# ref, its own lock) in the same BEAM as the host's compiled router, endpoint
# and sibling packages. The host resolves fresh from Hex; the runner resolves
# from the release ref's lock. When Phoenix changes a compiled-router shape
# between patch releases, the host router (new Phoenix) is dispatched by the
# runner's old Phoenix runtime and fails with
# `BadFunctionError: expected a function, got: {%{}, %{}}` in
# Phoenix.Router.__call__/5. One Phoenix/Plug/LiveView must serve both sides.
#
# Usage: elixir scripts/align_runner_lock_to_host.exs HOST_LOCK RUNNER_LOCK
# Only :hex entries are copied; a package missing from either side is untouched.
# Prints one `aligned <pkg> <from> -> <to>` line per change.
defmodule AlignRunnerLock do
  def run([host_path, runner_path]) do
    host = read!(host_path)
    runner = read!(runner_path)

    {aligned, changes} =
      Enum.reduce(runner, {runner, []}, fn {pkg, runner_entry}, {acc, changes} ->
        case Map.fetch(host, pkg) do
          {:ok, host_entry} when host_entry != runner_entry ->
            if hex?(host_entry) and hex?(runner_entry) do
              {Map.put(acc, pkg, host_entry),
               [{pkg, version(runner_entry), version(host_entry)} | changes]}
            else
              {acc, changes}
            end

          _same_or_absent ->
            {acc, changes}
        end
      end)

    for {pkg, from, to} <- Enum.sort(changes), do: IO.puts("aligned #{pkg} #{from} -> #{to}")

    body =
      aligned
      |> Enum.sort()
      |> Enum.map_join(",\n", fn {pkg, entry} ->
        "  #{inspect(Atom.to_string(pkg))}: #{inspect(entry, limit: :infinity, printable_limit: :infinity)}"
      end)

    File.write!(runner_path, "%{\n#{body},\n}\n")
  end

  defp read!(path) do
    # mix.lock uses quoted keys; capture the compiler's style warnings.
    {{map, _binding}, _diagnostics} = Code.with_diagnostics(fn -> Code.eval_file(path) end)
    true = is_map(map)
    map
  end

  defp hex?(entry), do: elem(entry, 0) == :hex
  defp version(entry), do: elem(entry, 2)
end

AlignRunnerLock.run(System.argv())
