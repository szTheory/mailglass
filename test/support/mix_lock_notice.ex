defmodule Mailglass.TestSupport.MixLockNotice do
  @moduledoc """
  Strips the one line Mix itself prints when another Mix process holds the
  `_build` lock: "Waiting for lock on the build directory (held by process N)",
  with any ANSI reset Mix prefixes it with.

  Tests that run a script which calls `mix run` capture stdout and stderr
  together, so under a partitioned or async suite that notice can land inside
  the captured output and break JSON decoding or byte-exact assertions. Only
  that single Mix-emitted line is removed; the script's own stdout and stderr
  still reach every assertion verbatim.
  """

  @notice ~r/^(?:\e\[[0-9;]*m)*Waiting for lock on the build directory[^\n]*\n/m

  @spec strip(String.t()) :: String.t()
  def strip(output) when is_binary(output), do: String.replace(output, @notice, "")
end
