defmodule Storybook.Foundations do
  @moduledoc false
  # Foundations page — orients a reader before the primitives. A `:page` story
  # renders custom markup (no component function). It carries no theme wrapper
  # itself because it documents, rather than exercises, the admin primitives
  # (PROJECT D-07/D-08). This Storybook is dev-only and never ships to adopters.
  #
  #   * Previews load the committed admin bundle (`priv/static/app.css`), served at
  #     `/dev/mail/css-<md5>` as the storybook `css_path`. There is no Tailwind or
  #     esbuild build here, so the zero-Node adopter guarantee and the
  #     `priv/static` drift gate (`mix verify.preview`) hold.
  #   * Admin components key off `data-theme="mailglass-light|mailglass-dark"`, which
  #     the review script mirrors from the header picker. Add no CSS alias from
  #     `class` to `data-theme` (TokenParityTest fails on one).
  #   * Deep Glass is allowlisted to active, selected, primary and focus surfaces.
  use PhoenixStorybook.Story, :page

  def doc, do: "The colours, type and themes the mailglass admin is built from."

  # This page is documentation, so it reads in Storybook's own style. PhoenixStorybook
  # wraps pages in the component sandbox, whose admin colours and fonts are undone here.
  def render(assigns) do
    ~H"""
    <style>
      .psb-sandbox:has(> .psb-welcome-page) { background: transparent !important; color: inherit !important; }
      .psb-sandbox:has(> .psb-welcome-page),
      .psb-welcome-page :not(code) { font-family: ui-sans-serif, system-ui, sans-serif !important; }
      .psb-welcome-page code { font-family: ui-monospace, SFMono-Regular, Menlo, monospace !important; }
    </style>
    <div class="psb-welcome-page">
      <h2>Light, dark and system</h2>
      <p>
        Pick a theme in the Storybook header to see flows and areas in light, dark or your
        device setting. Primitive pages keep their own fixed light and dark examples.
      </p>

      <h2>Colour</h2>
      <ul>
        <li><strong>Espresso</strong> #2A1D17 &bull; <strong>Deep Glass</strong> #0A6488 &bull;
          <strong>Bright Glass</strong> #6CC6F0</li>
        <li><strong>Sand</strong> #F6F1E8 &bull; <strong>Sunken Sand</strong> #ECE5D8 &bull;
          <strong>Roast</strong> #1D1713</li>
      </ul>
      <p>
        Deep Glass is the one accent. It marks what is active, selected, primary or focused.
      </p>

      <h2>Type</h2>
      <p>
        Atkinson Hyperlegible Next for text, Funnel Display for headings, and Atkinson
        Hyperlegible Mono for code and ids.
      </p>
    </div>
    """
  end
end
