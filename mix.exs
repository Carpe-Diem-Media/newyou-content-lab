defmodule Trial.MixProject do
  use Mix.Project

  def project do
    [
      app: :trial,
      version: "0.1.0",
      elixir: "~> 1.20.4",
      deps: [
        ash: "== 3.40.1",
        picosat_elixir: "== 0.2.3",
        phoenix: "== 1.8.18",
        phoenix_live_view: "== 1.2.16",
        mishka_gervaz: "== 0.0.14"
      ]
    ]
  end
end
