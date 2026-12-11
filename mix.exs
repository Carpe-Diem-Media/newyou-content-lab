defmodule Lab.MixProject do
  use Mix.Project

  def project,
    do: [
      app: :lab,
      version: "0.1.0",
      elixir: "~> 1.20",
      elixirc_paths: if(Mix.env() == :test, do: ["lib", "test/support"], else: ["lib"]),
      deps: deps(),
      aliases: ["assets.build": ["tailwind lab", "esbuild lab"]]
    ]

  def application, do: [mod: {Lab.Application, []}, extra_applications: [:logger, :crypto]]

  defp deps do
    [
      {:ash, "~> 3.40"},
      {:ash_postgres, "~> 2.16"},
      {:ash_state_machine, "~> 0.3.1"},
      {:picosat_elixir, "~> 0.2.3"},
      {:postgrex, "~> 0.23.0"},
      {:ecto_sql, "~> 3.15"},
      {:phoenix, "~> 1.8.18"},
      {:phoenix_live_view, "~> 1.2.16"},
      {:phoenix_html, "~> 4.3"},
      {:phoenix_ecto, "~> 4.7"},
      {:bandit, "~> 1.16"},
      {:jason, "~> 1.4"},
      {:esbuild, "~> 0.10", runtime: false},
      {:tailwind, "~> 0.5", runtime: false},
      {:lazy_html, ">= 0.1.15", only: :test},
      {:mishka_gervaz, "== 0.0.14", only: :test}
    ]
  end
end
