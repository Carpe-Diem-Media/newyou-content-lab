defmodule LabWeb.Router do
  use Phoenix.Router
  import Phoenix.Controller
  import Phoenix.LiveView.Router

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {LabWeb.Layouts, :root})
    plug(:protect_from_forgery)

    plug(:put_secure_browser_headers, %{
      "content-security-policy" =>
        "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; object-src 'none'; base-uri 'none'; form-action 'self'"
    })

    plug(:local_only)
  end

  defp local_only(conn, _) do
    if conn.host in ["localhost", "127.0.0.1"] or
         (Application.get_env(:lab, :env) == :test and conn.host == "www.example.com") do
      conn
      |> put_resp_header("cache-control", "private, no-store")
      |> put_resp_header("referrer-policy", "no-referrer")
      |> put_session(
        :live_socket_id,
        get_session(conn, :live_socket_id) || "sessions:" <> Ecto.UUID.generate()
      )
      |> put_session(
        :actor,
        get_session(conn, :actor) || if(conn.request_path == "/", do: "editor", else: "guest")
      )
    else
      conn |> send_resp(403, "Local demo only") |> halt()
    end
  end

  scope "/", LabWeb do
    pipe_through :browser
    post("/session", SessionController, :switch)
    get "/assets/private/:id", MediaController, :show

    live_session :staff, on_mount: [{LabWeb.Session, :staff}], layout: {LabWeb.Layouts, :app} do
      live("/", DeskLive, :overview)
      live("/posts", DeskLive, :posts)
      live("/pages", DeskLive, :pages)
      live("/workspace/:area", WorkspaceLive, :demo)
      live("/settings", WorkspaceLive, :settings)
      live("/library", DeskLive, :library)
      live("/queue", DeskLive, :queue)
      live("/calendar", DeskLive, :calendar)
      live("/history", DeskLive, :history)
      live("/edit/:id", BuilderLive, :edit)
      live("/versions/:id", VersionLive, :version)
      live("/media", MediaLive, :media)
    end

    live_session :reader, on_mount: [{LabWeb.Session, :reader}], layout: {LabWeb.Layouts, :app} do
      live("/reading", ReaderLive, :reading)
      live("/read/:id", ReaderLive, :read)
    end
  end
end
