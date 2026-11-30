defmodule MailglassDemoWeb.Storybook do
  @moduledoc """
  Dev-only PhoenixStorybook backend for the mailglass_admin component review surface.

  Hand-written per PROJECT D-07 — `mix phx.gen.storybook` is deliberately NOT run
  because the default scaffold introduces a `storybook.css`/`storybook.js` esbuild
  watcher build path. This phase reuses the already-served committed admin bundle as
  the sandbox stylesheet instead, so the zero-Node adopter guarantee and the
  `priv/static/app.css` drift gate (`mix verify.preview`) are both preserved.

  ## Sandbox styling (D-07)

  `css_path` is a REMOTE URL string — the absolute path of the served committed admin
  bundle route, `/dev/mail/css-<md5>`. PhoenixStorybook emits it as a plain `<link>` in
  the sandbox iframe; it is NOT a filesystem path and NOT a new asset build. The md5 is
  resolved at compile time from `MailglassAdmin.Controllers.Assets.css_hash/0` (the same
  hash the live admin layout uses), so the URL cache-busts whenever the bundle changes.

  `sandbox_class: "mg-admin-root"` matches the class the admin shell roots carry
  (`operator/shell.ex`, `preview_live.ex`), so component CSS scoped under `.mg-admin-root`
  resolves inside the explorer.

  ## Light, dark and system

  `color_mode: true` puts PhoenixStorybook's picker in the header. `js_path` combines
  production hook definitions with a Demo-only adapter that mirrors that choice onto
  `data-theme` (`mailglass-light`/`mailglass-dark`) for the Storybook page, each preview
  sandbox and each story theme root. Stories add no theme control of their own. The
  Appearance control of a previewed screen stays part of that screen, and its choice
  overrides the header for that story until the header choice changes again.

  ## Page behaviour

  `js_path` ends with `MailglassAdmin.Controllers.Assets.page_js_body/0`, the same
  document-level script the admin bundle runs: help tooltips, local timestamps, menu
  dismissal and copy controls. It needs no server, so a static preview behaves like the
  screen. Without it a help tooltip is never positioned and so never shows.

  The adapter only reads PhoenixStorybook's stored choice; it creates no socket and
  never writes the authenticated host preference. Its guarded hash route is declared
  only while the dev-only PhoenixStorybook dependency is available; no Admin bootstrap
  or esbuild watcher is added to `config/dev.exs`.

  This module and every `*.story.exs` live in the DEMO app, never under
  `mailglass_admin/lib/` (D-06) — the admin package's `:files` glob would otherwise
  tarball them to adopters and break their compile, since `phoenix_storybook` is a
  dev-only dep absent from the shipped package.
  """

  @theme_adapter_js ~S"""
  window.storybook = window.storybook || {}
  window.storybook.Hooks = window.MailglassAdminHooks

  ;(() => {
    // PhoenixStorybook's header picker stores the choice under this key. The admin
    // bundle themes by `data-theme`, not by a CSS class, so the choice is mirrored
    // onto the page, every preview sandbox and every story theme root.
    const storageKey = "psb_selected_color_mode"
    const ownerSelector = '[data-theme-owner$="-story"]'
    const targetSelector = ".psb-sandbox.mg-admin-root," + ownerSelector
    // `data-theme` alone is not watched, so a theme set by hand on a preview stays.
    const stateAttributes = ["data-theme-preference", "data-theme-os", "data-theme-resolved"]
    const darkQuery = "(prefers-color-scheme: dark)"
    const media = window.matchMedia(darkQuery)
    // A previewed screen's Appearance control overrides the header picker for that
    // root only.
    let overrides = new WeakMap()
    let storybookPreference = readPreference()

    function valid(preference) {
      return ["light", "dark", "system"].includes(preference) ? preference : "system"
    }

    function readPreference() {
      try {
        return valid(window.localStorage.getItem(storageKey))
      } catch (_error) {
        return "system"
      }
    }

    function desired(element) {
      const preference = overrides.get(element) || storybookPreference
      const os = media.matches ? "dark" : "light"
      return { preference, os, resolved: preference === "system" ? os : preference }
    }

    function stale(element) {
      const { preference, os, resolved } = desired(element)
      return element.dataset.themePreference !== preference ||
        element.dataset.themeOs !== os ||
        element.dataset.themeResolved !== resolved
    }

    // A previewed screen's own Appearance control has no server behind it here, so
    // move its selected state in place. Its classes are swapped, never restated.
    function showScreenChoice(owner, preference) {
      owner.querySelectorAll("fieldset").forEach(fieldset => {
        const inputs = [...fieldset.querySelectorAll("input[phx-value-theme]")]
        const next = inputs.find(input => input.getAttribute("phx-value-theme") === preference)
        const previous = inputs.find(input => input.hasAttribute("checked"))
        if (!next || !previous) return
        if (next !== previous) {
          const from = previous.closest("label")
          const to = next.closest("label")
          ;[from.className, to.className] = [to.className, from.className]
          previous.removeAttribute("checked")
          next.setAttribute("checked", "")
        }
        next.checked = true
      })
    }

    function apply(element) {
      const { preference, os, resolved } = desired(element)
      element.dataset.themePreference = preference
      element.dataset.themeOs = os
      element.dataset.themeResolved = resolved
      element.dataset.theme = resolved === "dark" ? "mailglass-dark" : "mailglass-light"
      if (element.matches(ownerSelector)) showScreenChoice(element, preference)
    }

    // A story with its own theme root is the only themed element in its preview.
    // Everything else themes the page and its preview sandboxes.
    function targets() {
      const owners = [...document.querySelectorAll(ownerSelector)]
      if (owners.length > 0) return owners
      return [document.documentElement, ...document.querySelectorAll(targetSelector)]
    }

    function applyAll() {
      targets().forEach(apply)
    }

    function choose(preference) {
      storybookPreference = valid(preference)
      overrides = new WeakMap()
      applyAll()
    }

    function adoptWithin(node) {
      if (!(node instanceof Element)) return
      const wanted = new Set(targets())
      const added = [
        ...(node.matches(targetSelector) ? [node] : []),
        ...node.querySelectorAll(targetSelector)
      ]
      added.filter(element => wanted.has(element)).forEach(apply)
    }

    // On an OS theme change under "System", PhoenixStorybook's color mode hook reloads
    // every preview, dropping its state. Previews are re-themed in place here instead,
    // so the Storybook shell ignores that one listener and updates its own chrome.
    if (!window.location.pathname.includes("/storybook/iframe/")) {
      const nativeMatchMedia = window.matchMedia.bind(window)
      window.matchMedia = query => {
        const list = nativeMatchMedia(query)
        if (query === darkQuery) list.addEventListener = () => {}
        return list
      }
      media.addEventListener("change", () => {
        const root = document.documentElement
        if (storybookPreference !== "system" || !("psbColorMode" in root.dataset)) return
        root.classList.toggle("psb:dark", media.matches)
      })

      // Flow stories show whole screens, where the generated code under each state is
      // only noise. PhoenixStorybook has no switch for it; component stories keep it.
      const style = document.createElement("style")
      // Storybook's own dark-mode colour for the line under a state heading is too dim.
      style.textContent =
        '[id^="story-variations-storybook_flows_"] [id$="-code"] { display: none !important; }' +
        '.psb\\:dark .psb-variation-block .psb-doc' +
        ' { color: var(--psb-color-slate-400, #94a3b8) !important; }'
      document.head.appendChild(style)
    }

    window.addEventListener("psb:set-color-mode", event => choose(event.detail?.mode))
    // Preview iframes hear a header-picker change through the storage event.
    window.addEventListener("storage", event => {
      if (event.key === storageKey) choose(event.newValue)
    })
    media.addEventListener("change", applyAll)
    document.addEventListener("click", event => {
      const control = event.target.closest?.("input[phx-value-theme]")
      const owner = control?.closest(ownerSelector)
      if (!owner) return
      overrides.set(owner, valid(control.getAttribute("phx-value-theme")))
      apply(owner)
    })

    // A page update restores the server-rendered theme state; put the choice back.
    function restore(element) {
      if (targets().includes(element) && stale(element)) apply(element)
    }

    const observer = new MutationObserver(records => {
      records.forEach(record => {
        if (record.type === "attributes") restore(record.target)
        else record.addedNodes.forEach(adoptWithin)
      })
    })
    // Wait for the document, so a story's theme root is known before choosing targets.
    function start() {
      observer.observe(document.documentElement, {
        childList: true, subtree: true, attributeFilter: stateAttributes
      })
      applyAll()
    }

    if (document.readyState === "loading") {
      document.addEventListener("DOMContentLoaded", start, { once: true })
    } else {
      start()
    }

    window.addEventListener("pagehide", () => observer.disconnect(), { once: true })
  })();
  """

  @review_hooks MailglassAdmin.Controllers.Assets.hooks_body()
  @page_js MailglassAdmin.Controllers.Assets.page_js_body()
  @review_js @review_hooks <> "\n" <> @theme_adapter_js <> "\n" <> @page_js
  @review_js_hash Base.encode16(:crypto.hash(:md5, @review_js), case: :lower)
  @configured_review_js_hash "320d79f49dae2c24e79efbb3dddb32a2"

  if @review_js_hash != @configured_review_js_hash do
    raise "Update the Storybook review JS path hash to #{@review_js_hash}"
  end

  use PhoenixStorybook,
    otp_app: :mailglass_demo,
    content_path: Path.expand("../../storybook", __DIR__),
    # Remote URL of the served committed admin bundle (D-07). NOT a filesystem path.
    css_path: "/dev/mail/css-" <> MailglassAdmin.Controllers.Assets.css_hash(),
    js_path: "/dev/storybook-review-js-320d79f49dae2c24e79efbb3dddb32a2",
    sandbox_class: "mg-admin-root",
    color_mode: true,
    color_mode_sandbox_dark_class: "mg-storybook-dark",
    title: "mailglass admin"

  @doc false
  def js_body, do: @review_js

  @doc false
  def js_hash, do: @review_js_hash

  @doc false
  def init(:js), do: :js

  @doc false
  def call(conn, :js) do
    if conn.path_params["md5"] == @review_js_hash do
      conn
      |> Plug.Conn.put_resp_header("content-type", "application/javascript; charset=utf-8")
      |> Plug.Conn.put_resp_header("cache-control", "public, max-age=31536000, immutable")
      |> Plug.Conn.send_resp(200, @review_js)
      |> Plug.Conn.halt()
    else
      conn
      |> Plug.Conn.send_resp(404, "")
      |> Plug.Conn.halt()
    end
  end
end
