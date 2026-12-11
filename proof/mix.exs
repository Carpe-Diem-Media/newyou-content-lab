defmodule Compatibility.MixProject do
  use Mix.Project

  def project do
    {base, []} = Code.eval_file("base.exs", __DIR__)

    extra =
      case System.fetch_env!("CASE") do
        "base" ->
          []

        "chelekom" ->
          [mishka_chelekom: "== 0.0.10"]

        "installer" ->
          [mishka_installer: "== 0.1.18"]

        "full" ->
          [
            mishka_cms_core: "== 0.0.8",
            mishka_cms_builder: "== 0.0.3",
            mishka_blog: "== 0.0.5",
            mishka_document: "== 0.0.5"
          ]

        "core" ->
          [mishka_cms_core: "== 0.0.8"]

        "admin" ->
          [mishka_gervaz: "== 0.0.14"]

        "slug" ->
          [mishka_slug: "== 0.0.4"]

        "migration" ->
          [mishka_cms_migration: "== 0.0.5"]
      end

    [app: :resolution, version: "0.1.0", deps: base ++ extra]
  end
end
