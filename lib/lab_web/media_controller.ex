defmodule LabWeb.MediaController do
  use LabWeb, :controller

  def show(conn, %{"id" => id} = params) do
    actor = Lab.Actor.get(get_session(conn, :actor))

    case Lab.Media.bytes(actor, id, params["article"]) do
      {:ok, bytes} ->
        conn
        |> put_resp_content_type("image/png")
        |> put_resp_header("cache-control", "private, no-store")
        |> put_resp_header("x-content-type-options", "nosniff")
        |> send_resp(200, bytes)

      _ ->
        send_resp(conn, 404, "Not found")
    end
  end
end
