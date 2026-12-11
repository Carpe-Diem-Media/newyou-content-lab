defmodule SlugProbe.MixProject do
  use Mix.Project
  def project, do: [app: :slug_probe, version: "0.1.0", deps: [mishka_slug: "== 0.0.4"]]
end
