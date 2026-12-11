defmodule Lab.Application do
  use Application
  def start(_, _) do
    Supervisor.start_link([Lab.Repo, {Phoenix.PubSub, name: Lab.PubSub}], strategy: :one_for_one, name: Lab.Supervisor)
  end
end
