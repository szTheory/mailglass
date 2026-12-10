defmodule Mix.Tasks.Mailglass.Repo.Hygiene do
  use Boundary, classify_to: Mailglass
  use Mix.Task

  @shortdoc "Audit Mailglass repo release hygiene"

  @moduledoc since: "1.3.0"
  @moduledoc """
  Audits repository release hygiene before release or milestone work.

  ## Usage

      mix mailglass.repo.hygiene --check
      mix mailglass.repo.hygiene --check --format json
      mix mailglass.repo.hygiene --apply

  `--check` is read-only. `--apply` only performs deterministic local cleanup:
  it creates a preservation branch when local state is dirty or ahead of its
  upstream. It does not delete work or merge PRs.
  """

  @impl Mix.Task
  def run(argv) do
    {opts, rest, invalid} =
      OptionParser.parse(argv,
        strict: [check: :boolean, apply: :boolean, format: :string],
        aliases: [c: :check]
      )

    validate_cli!(opts, rest, invalid)

    mode = if opts[:apply], do: :apply, else: :check
    format = opts[:format] || "text"
    repo = File.cwd!()

    result =
      if mode == :apply do
        apply_safe_actions(repo)
        audit(repo)
      else
        audit(repo)
      end

    emit(result, format)

    case result.status do
      :pass -> :ok
      # A non-verdict must be observably different from a confirmed alarm in
      # the workflow log and to any consumer -- and it must never be 0 (that
      # would convert an unobservable control into a permanent green, the
      # same failure class the release-please gate refuses). D-34.
      :cannot_check -> exit({:shutdown, 2})
      _blocked -> exit({:shutdown, 1})
    end
  end

  def audit(repo) do
    checks = [
      git_state(repo),
      ci_state(repo),
      branch_protection(repo),
      pull_requests(repo),
      stale_branches(repo),
      release_workflows(repo)
    ]

    %{
      status: status(checks),
      reason: reason(checks),
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      repo: repo,
      checks: checks
    }
  end

  defp validate_cli!(opts, rest, invalid) do
    if opts[:check] && opts[:apply] do
      Mix.raise("Delivery blocked: choose either --check or --apply, not both.")
    end

    if opts[:format] && opts[:format] not in ["text", "json"] do
      Mix.raise("Delivery blocked: --format must be text or json.")
    end

    if rest != [] do
      Mix.raise("Delivery blocked: unknown args #{Enum.join(rest, " ")}")
    end

    if invalid != [] do
      flags = invalid |> Enum.map(fn {key, _} -> "--#{key}" end) |> Enum.join(", ")
      Mix.raise("Delivery blocked: unknown args #{flags}")
    end
  end

  defp apply_safe_actions(repo) do
    state = git_state(repo)

    dirty? = get_in(state, [:details, :dirty]) == true
    ahead = get_in(state, [:details, :ahead]) || 0

    if dirty? || ahead > 0 do
      branch = "preserve/repo-hygiene-#{timestamp()}"
      {_, 0} = git(repo, ["branch", branch])
      Mix.shell().info("Created preservation branch #{branch}.")
    else
      Mix.shell().info("No local preservation branch needed.")
    end
  end

  defp git_state(repo) do
    dirty_output = git_output(repo, ["status", "--porcelain"])
    branch = git_output(repo, ["branch", "--show-current"]) |> String.trim()

    {ahead, behind, upstream_status} =
      case git(repo, ["rev-list", "--left-right", "--count", "@{upstream}...HEAD"]) do
        {output, 0} ->
          [behind, ahead] =
            output
            |> String.trim()
            |> String.split(~r/\s+/, trim: true)
            |> Enum.map(&String.to_integer/1)

          {ahead, behind, :ok}

        {output, _} ->
          {0, 0, %{status: "cannot-check", message: String.trim(output)}}
      end

    dirty? = String.trim(dirty_output) != ""

    details = %{
      branch: branch,
      dirty: dirty?,
      ahead: ahead,
      behind: behind,
      upstream: upstream_status
    }

    case upstream_status do
      :ok ->
        blocked? = dirty? || ahead > 0 || behind > 0

        check(
          :git_state,
          if(blocked?, do: :blocked, else: :pass),
          if(blocked?,
            do: "Local git state is not release-clean.",
            else: "Local git state is clean and aligned with upstream."
          ),
          details
        )

      _ when dirty? ->
        check(:git_state, :blocked, "Local git state is not release-clean.", details)

      _ ->
        cannot_check(
          :git_state,
          "Git upstream comparison could not be established; configure a resolvable upstream and retry.",
          details
        )
    end
  end

  defp ci_state(repo) do
    sha = git_output(repo, ["rev-parse", "HEAD"]) |> String.trim()

    cond do
      System.find_executable("gh") == nil ->
        cannot_check(:ci_state, "GitHub CLI is not installed; CI state was not checked.", %{
          sha: sha
        })

      true ->
        args = [
          "run",
          "list",
          "--workflow",
          "ci.yml",
          "--commit",
          sha,
          "--limit",
          "1",
          "--json",
          "headSha,conclusion,status,url"
        ]

        case cmd(repo, "gh", args) do
          {json, 0} ->
            case Jason.decode(json) do
              {:ok, runs} when is_list(runs) ->
                run = List.first(runs)
                ci_details = %{sha: sha, latest: run}

                if run && run["headSha"] == sha && run["status"] == "completed" &&
                     run["conclusion"] == "success" do
                  check(:ci_state, :pass, "Latest CI is green on this SHA.", ci_details)
                else
                  check(
                    :ci_state,
                    :blocked,
                    "No successful ci.yml run was found on this SHA.",
                    ci_details
                  )
                end

              {:ok, _response} ->
                cannot_check(
                  :ci_state,
                  "GitHub CI returned an unexpected GitHub CI response; inspect the run-list output and retry.",
                  %{sha: sha}
                )

              {:error, _reason} ->
                cannot_check(
                  :ci_state,
                  "GitHub CI returned a malformed GitHub CI response; inspect the run-list output and retry.",
                  %{sha: sha}
                )
            end

          {output, _} ->
            cannot_check(:ci_state, "GitHub CI state was not checked.", %{
              error: String.trim(output)
            })
        end
    end
  end

  defp branch_protection(repo) do
    script = Path.join(repo, "scripts/verify-branch-protection.sh")

    cond do
      !File.exists?(script) ->
        cannot_check(:branch_protection, "Branch-protection verifier is missing.", %{})

      System.find_executable("gh") == nil ->
        cannot_check(
          :branch_protection,
          "GitHub CLI is not installed; install gh before verifying branch protection.",
          %{}
        )

      System.get_env("GH_TOKEN") in [nil, ""] ->
        cannot_check(
          :branch_protection,
          "GH_TOKEN is missing; set a token with branch-protection read access before verifying.",
          %{}
        )

      true ->
        case cmd(repo, script, ["main"]) do
          {output, 0} ->
            check(:branch_protection, :pass, "Branch protection matches expected rules.", %{
              output: String.trim(output)
            })

          {output, _} ->
            trimmed_output = String.trim(output)

            if String.starts_with?(trimmed_output, "DRIFT:") do
              check(
                :branch_protection,
                :blocked,
                "Branch protection differs from expected rules.",
                %{
                  output: trimmed_output
                }
              )
            else
              cannot_check(
                :branch_protection,
                "Branch protection could not be verified; check GitHub access and retry.",
                %{output: trimmed_output}
              )
            end
        end
    end
  end

  defp pull_requests(repo) do
    if System.find_executable("gh") == nil do
      cannot_check(:pull_requests, "GitHub CLI is not installed; open PRs were not checked.", %{})
    else
      args = [
        "pr",
        "list",
        "--state",
        "open",
        "--limit",
        "100",
        "--json",
        "number,title,isDraft,headRefName,updatedAt,mergeStateStatus,createdAt,statusCheckRollup"
      ]

      case cmd(repo, "gh", args) do
        {json, 0} ->
          case Jason.decode(json) do
            {:ok, prs} when is_list(prs) ->
              {status, reason} = pr_predicate(prs)

              check(:pull_requests, status, pr_message(status, reason, prs), %{
                open_count: length(prs),
                prs: prs,
                reason: reason
              })

            {:ok, _response} ->
              cannot_check(
                :pull_requests,
                "GitHub PR list returned an unexpected GitHub PR response; inspect the PR-list output and retry.",
                %{}
              )

            {:error, _reason} ->
              cannot_check(
                :pull_requests,
                "GitHub PR list returned a malformed GitHub PR response; inspect the PR-list output and retry.",
                %{}
              )
          end

        {output, _} ->
          cannot_check(:pull_requests, "Open PR state was not checked.", %{
            error: String.trim(output)
          })
      end
    end
  end

  defp stale_branches(repo) do
    {output, status} =
      git(repo, [
        "for-each-ref",
        "refs/heads",
        "--format=%(refname:short)|%(upstream:short)|%(committerdate:unix)"
      ])

    if status != 0 do
      cannot_check(:stale_branches, "Local branches were not checked.", %{
        error: String.trim(output)
      })
    else
      now = DateTime.utc_now() |> DateTime.to_unix()
      max_age = 30 * 24 * 60 * 60

      branches =
        output
        |> String.split("\n", trim: true)
        |> Enum.map(&parse_branch/1)
        |> Enum.reject(&(&1.name == "main"))

      stale = Enum.filter(branches, &(now - &1.committed_at > max_age))

      check(
        :stale_branches,
        :pass,
        "Local branch inventory captured.",
        %{stale_count: length(stale), stale: stale}
      )
    end
  end

  defp release_workflows(repo) do
    release_please = read(repo, ".github/workflows/release-please.yml")
    publish_hex = read(repo, ".github/workflows/publish-hex.yml")
    smoke = read(repo, ".github/workflows/post-publish-smoke.yml")
    publish_admin = job_block(publish_hex, "publish-admin")

    findings =
      []
      |> require_text(
        release_please,
        "RELEASE_PLEASE_PAT",
        "release-please uses RELEASE_PLEASE_PAT"
      )
      |> require_text(publish_hex, "workflow_dispatch", "publish-hex keeps fallback dispatch")
      |> require_text(
        publish_admin,
        "needs.publish-core.result == 'success'",
        "admin waits on core publish"
      )
      |> require_text(
        publish_admin,
        "needs.approve-release.result == 'success'",
        "admin waits on the release checkpoint"
      )
      |> require_text(smoke, "mailglass_inbound", "post-publish smoke checks inbound package")

    status =
      if Enum.all?(findings, & &1.pass) do
        :pass
      else
        :blocked
      end

    check(:release_workflows, status, "Release workflow readiness checked.", %{findings: findings})
  end

  # The text of one top-level job in a workflow file: from its "  <job>:" line to
  # the next two-space-indented job key (or end of file). A bare String.contains?
  # over the whole file would be satisfied by any other job carrying the same
  # expression.
  defp job_block(source, job) do
    case Regex.run(~r/^  #{Regex.escape(job)}:\n(?:(?!  [a-z][\w-]*:\n).*\n?)*/m, source) do
      [block | _] -> block
      nil -> ""
    end
  end

  defp require_text(findings, source, text, label) do
    [%{label: label, pass: String.contains?(source, text)} | findings]
  end

  defp read(repo, path) do
    repo
    |> Path.join(path)
    |> File.read()
    |> case do
      {:ok, contents} -> contents
      {:error, _} -> ""
    end
  end

  # D-35 (166-06 CTRL-05): open >14d or failing a required check, not any
  # open PR at all -- a freshly opened healthy PR must not turn this red.
  defp pr_predicate(prs) do
    stale = Enum.filter(prs, &pr_stale?/1)
    failing = Enum.filter(prs, &pr_failing_check?/1)

    cond do
      stale != [] and failing != [] ->
        {:blocked, "open PR(s) exceed the 14-day age threshold and have a failing required check"}

      stale != [] ->
        {:blocked, "open PR(s) exceed the 14-day age threshold"}

      failing != [] ->
        {:blocked, "open PR(s) have a failing required check"}

      true ->
        {:pass, nil}
    end
  end

  defp pr_stale?(pr) do
    with created when is_binary(created) <- Map.get(pr, "createdAt"),
         {:ok, created_at, _offset} <- DateTime.from_iso8601(created) do
      # Whole-day granularity, not raw elapsed seconds: a PR opened exactly
      # 14 days ago must not flip to blocked purely from the few seconds of
      # audit-run latency between "createdAt" and this comparison.
      age_days = div(DateTime.diff(DateTime.utc_now(), created_at, :second), 86_400)
      age_days > 14
    else
      _ -> false
    end
  end

  # A malformed or missing rollup classifies to not-failing here -- a decode
  # failure on the whole PR-list response still routes to cannot-check
  # upstream, never silently to pass (T-166-23).
  defp pr_failing_check?(pr) do
    case Map.get(pr, "statusCheckRollup") do
      rollup when is_list(rollup) -> Enum.any?(rollup, &check_conclusion_failing?/1)
      _not_a_list -> false
    end
  end

  defp check_conclusion_failing?(%{"conclusion" => conclusion}) when is_binary(conclusion) do
    String.upcase(conclusion) in ~w(FAILURE TIMED_OUT CANCELLED ACTION_REQUIRED STARTUP_FAILURE)
  end

  defp check_conclusion_failing?(_), do: false

  defp pr_message(:pass, _reason, []), do: "No open PRs."
  defp pr_message(:pass, _reason, prs), do: "#{length(prs)} open PR(s), none blocking."

  defp pr_message(:blocked, reason, prs),
    do: "#{length(prs)} open PR(s) require disposition before release: #{reason}."

  defp parse_branch(line) do
    [name, upstream, committed_at] = String.split(line, "|", parts: 3)

    %{
      name: name,
      upstream: blank_to_nil(upstream),
      committed_at: String.to_integer(committed_at)
    }
  end

  defp blank_to_nil(""), do: nil
  defp blank_to_nil(value), do: value

  defp status(checks) do
    cond do
      Enum.any?(checks, &(&1.status == :cannot_check)) -> :cannot_check
      Enum.any?(checks, &(&1.status == :blocked)) -> :blocked
      true -> :pass
    end
  end

  defp reason(checks) do
    case status(checks) do
      :pass ->
        "All repository hygiene checks passed."

      aggregate_status ->
        checks
        |> Enum.find(&(&1.status == aggregate_status))
        |> Map.fetch!(:message)
    end
  end

  defp check(name, status, message, details) do
    %{name: name, status: status, message: message, details: details}
  end

  defp cannot_check(name, message, details) do
    check(name, :cannot_check, message, details)
  end

  defp emit(result, "json") do
    result
    |> encode_statuses()
    |> Jason.encode!(pretty: true)
    |> Mix.shell().info()
  end

  defp emit(result, "text") do
    Mix.shell().info("Repo hygiene: #{external_status(result.status)}")

    Enum.each(result.checks, fn check ->
      Mix.shell().info("#{external_status(check.status)} #{check.name}: #{check.message}")
    end)
  end

  defp encode_statuses(%{checks: checks} = result) do
    %{result | status: external_status(result.status), checks: Enum.map(checks, &encode_statuses/1)}
  end

  defp encode_statuses(%{status: status} = check), do: %{check | status: external_status(status)}

  defp external_status(:cannot_check), do: "cannot-check"
  defp external_status(status), do: to_string(status)

  defp timestamp do
    DateTime.utc_now()
    |> DateTime.truncate(:second)
    |> DateTime.to_iso8601(:basic)
    |> String.replace("Z", "")
  end

  defp git_output(repo, args) do
    repo
    |> git(args)
    |> elem(0)
  end

  defp git(repo, args), do: cmd(repo, "git", args)

  defp cmd(repo, executable, args) do
    System.cmd(executable, args, cd: repo, stderr_to_stdout: true)
  end
end
