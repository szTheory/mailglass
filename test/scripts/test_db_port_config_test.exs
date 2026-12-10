defmodule Mailglass.Scripts.TestDbPortConfigTest do
  use ExUnit.Case, async: false

  # Every package's test database config must honor POSTGRES_PORT, then PGPORT,
  # then default to 5432, so the suite can be pointed at an isolated Postgres.

  @repo_root Path.expand("../..", __DIR__)

  @configs [
    {"config/test.exs", :mailglass, Mailglass.TestRepo},
    {"mailglass_admin/config/test.exs", :mailglass, MailglassAdmin.TestRepo},
    {"mailglass_inbound/config/test.exs", :mailglass, MailglassInbound.TestRepo},
    {"reference/demo_app/config/test.exs", :mailglass_demo, MailglassDemo.Repo},
    {"reference/demo_app/config/dev.exs", :mailglass_demo, MailglassDemo.Repo},
    {"reference/host_app/config/dev.exs", nil, nil}
  ]

  @vars ["POSTGRES_PORT", "PGPORT"]

  setup do
    saved = Map.new(@vars, &{&1, System.get_env(&1)})

    on_exit(fn ->
      Enum.each(saved, fn
        {k, nil} -> System.delete_env(k)
        {k, v} -> System.put_env(k, v)
      end)
    end)
  end

  defp port_for(path, env) do
    Enum.each(@vars, &System.delete_env/1)
    Enum.each(env, fn {k, v} -> System.put_env(k, v) end)

    config = Config.Reader.read!(Path.join(@repo_root, path), env: :test, target: :host)

    for {_app, kw} <- config, {_repo, opts} <- kw, is_list(opts), Keyword.has_key?(opts, :port) do
      opts[:port]
    end
  end

  for {path, _, _} <- @configs do
    test "#{path} resolves the database port from the environment" do
      path = unquote(path)
      assert port_for(path, []) == [5432]
      assert port_for(path, [{"PGPORT", "55441"}]) == [55441]
      assert port_for(path, [{"POSTGRES_PORT", "55440"}]) == [55440]
      assert port_for(path, [{"POSTGRES_PORT", "55440"}, {"PGPORT", "55441"}]) == [55440]
    end
  end
end
