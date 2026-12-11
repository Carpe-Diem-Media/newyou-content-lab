defmodule Lab.Application do
  use Application

  def start(_, _) do
    workers =
      if Application.get_env(:lab, :env) in [:dev, :test] and
           Application.get_env(:phoenix, :serve_endpoints, false), do: [Lab.Scheduler], else: []

    Supervisor.start_link(
      [Lab.Repo, {Phoenix.PubSub, name: Lab.PubSub}, LabWeb.Endpoint] ++ workers,
      strategy: :one_for_one,
      name: Lab.Supervisor
    )
  end
end
