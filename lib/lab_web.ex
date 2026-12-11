defmodule LabWeb do
  defmacro __using__(:live_view) do
    quote do
      use Phoenix.LiveView
      import LabWeb.UI
    end
  end

  defmacro __using__(:controller) do
    quote do
      use Phoenix.Controller, formats: [:html]
      import Plug.Conn
    end
  end
end

defmodule LabWeb.UI do
  def t("af", _, af), do: af
  def t(_, en, _), do: en
end
