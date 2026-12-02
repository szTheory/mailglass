#!/usr/bin/env bash
# Keeps the local Storybook server running. A compile error takes the reloader
# down with the endpoint module, so restart until the source compiles again.
here="$(cd "$(dirname "$0")" && pwd)"
export ASDF_ERLANG_VERSION=27.3.4.13 ASDF_ELIXIR_VERSION=1.18.4-otp-27 MIX_ENV=dev
cd /Users/jon/projects/mailglass/reference/demo_app || exit 1
while true; do
  mix run --no-start "$here/storybook_dev.exs"
  echo "storybook server exited ($?), restarting in 3s"
  sleep 3
done
