defmodule Lab.Scheduler do
  use GenServer
  require Logger
  def start_link(_), do: GenServer.start_link(__MODULE__, nil, name: __MODULE__)
  def init(nil), do: {:ok, nil, {:continue, :poll}}
  def handle_continue(:poll, state), do: handle_info(:poll, state)

  def handle_info(:poll, state) do
    try do
      Lab.Publishing.tick()
    rescue
      e -> Logger.error("Schedule scan failed (#{inspect(e.__struct__)}). Retrying next scan.")
    end

    Process.send_after(self(), :poll, 3000)
    {:noreply, state}
  end
end
