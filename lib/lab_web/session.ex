defmodule LabWeb.SessionController do
  use LabWeb, :controller

  def switch(conn, %{"role" => role, "lang" => lang} = params) when lang in ["en", "af"] do
    actor = Lab.Actor.get(role)

    if actor.role in Lab.Actor.choices() do
      if topic = get_session(conn, :live_socket_id),
        do: LabWeb.Endpoint.broadcast(topic, "disconnect", %{})

      path = Map.get(params, "return", "/")

      dest =
        cond do
          not Lab.Actor.staff?(actor) ->
            "/reading"

          is_binary(path) and
              Regex.match?(
                ~r{\A/(?:posts|pages|settings|workspace/[a-z-]+|library|queue|calendar|history|media|(?:edit|versions)/[a-f0-9-]+)?\z},
                path
              ) ->
            if String.starts_with?(path, ["/versions/", "/edit/"]) && is_binary(params["from"]),
              do: LabWeb.Admin.link(path, LabWeb.Admin.origin(params["from"])),
              else: path

          true ->
            "/"
        end

      conn
      |> configure_session(renew: true)
      |> put_session(:actor, actor.id)
      |> put_session(:lang, lang)
      |> put_session(:live_socket_id, "sessions:" <> Ecto.UUID.generate())
      |> redirect(to: dest)
    else
      send_resp(conn, 403, "Unavailable")
    end
  end

  def switch(conn, _), do: send_resp(conn, 400, "Invalid selection")
end

defmodule LabWeb.Session do
  import Phoenix.Component
  import Phoenix.LiveView

  def on_mount(mode, params, session, socket) do
    actor = Lab.Actor.get(session["actor"])

    if mode == :staff and not Lab.Actor.staff?(actor) do
      {:halt, redirect(socket, to: "/reading")}
    else
      path =
        case socket.assigns.live_action do
          :version -> "/versions/" <> params["id"]
          :edit -> "/edit/" <> params["id"]
          :overview -> "/"
          :demo -> "/workspace/" <> params["area"]
          other -> "/#{other}"
        end

      {:cont,
       assign(socket,
         actor: actor,
         lang: session["lang"] || "en",
         return_path: path,
         area: if(socket.assigns.live_action == :demo, do: params["area"], else: "content")
       )}
    end
  end
end
