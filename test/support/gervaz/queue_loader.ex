defmodule Lab.Test.GervazQueueLoader do
  @moduledoc false
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Table.Web.DataLoader.PaginationHandler.Default

  # The caller supplies the same actor-scoped Ash query used by the native comparison.
  def read(query, actor, action \\ :read) do
    state = %State{static: %State.Static{config: %{}, page_size: nil}, current_user: actor}

    case Default.load_page(state, query, 1, action, nil) do
      {_, %{results: results}, _, _} -> {:ok, results}
      {:error, error} -> {:error, error}
    end
  end

  def native(query, actor, action \\ :read) do
    query |> Ash.Query.for_read(action, %{}, actor: actor) |> Ash.read()
  end
end
