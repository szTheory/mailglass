# Local Storybook server for UI iteration. Not part of the repository.
# Run from reference/demo_app: mix run --no-start <this file>
env = Application.fetch_env!(:mailglass_demo, MailglassDemoWeb.Endpoint)

Application.put_env(
  :mailglass_demo,
  MailglassDemoWeb.Endpoint,
  Keyword.put(env, :http, ip: {127, 0, 0, 1}, port: String.to_integer(System.get_env("STORYBOOK_PORT", "4035")))
)

{:ok, _} = Application.ensure_all_started(:mailglass_demo)
IO.puts("storybook ready")

root = Path.expand("../..")

globs = [
  "lib/**/*.{ex,heex}",
  "mailglass_admin/lib/**/*.{ex,heex}",
  "mailglass_admin/priv/static/app.css",
  "mailglass_inbound/lib/**/*.{ex,heex}",
  "reference/persona_spec/*.ex",
  "reference/demo_app/{lib,dev}/**/*.{ex,heex}"
]

snapshot = fn ->
  for glob <- globs,
      file <- Path.wildcard(Path.join(root, glob)),
      {:ok, stat} <- [File.stat(file, time: :posix)],
      do: {file, stat.mtime, stat.size}
end

watch = fn watch, previous ->
  Process.sleep(500)
  current = snapshot.()

  if current != previous do
    IO.inspect(Phoenix.CodeReloader.reload(MailglassDemoWeb.Endpoint), label: "reload")
  end

  watch.(watch, current)
end

watch.(watch, snapshot.())
