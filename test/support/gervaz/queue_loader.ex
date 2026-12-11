defmodule Lab.Test.GervazQueueLoader do
  @moduledoc false
  alias MishkaGervaz.Table.Web.State
  alias MishkaGervaz.Table.Web.DataLoader.PaginationHandler.Default

  def read(query, actor, page, size) do
    static = %State.Static{config: %{pagination: %{type: :numbered}}, page_size: size}
    state = %State{static: static, current_user: actor}

    case Default.load_page(state, query, page, :desk, nil) do
      {^page, result, _, _} -> {:ok, result}
      {:error, error} -> {:error, error}
    end
  end
end
