defmodule Storybook.Primitives do
  @moduledoc false
  use PhoenixStorybook.Index

  def folder_name, do: "Primitives"
  def folder_index, do: 1

  def entry("nav_link"), do: [name: "Nav link"]
  def entry("nav_pill"), do: [name: "Nav pill"]
  def entry("stat_card"), do: [name: "Stat card"]
  def entry("tenant_chip"), do: [name: "Tenant chip"]
  def entry("theme_picker"), do: [name: "Theme picker"]
end
