defmodule LabWeb.Endpoint do
  use Phoenix.Endpoint, otp_app: :lab

  @session [
    store: :cookie,
    key: "_folio_admin",
    signing_salt: "synthetic-lab",
    same_site: "Strict",
    http_only: true
  ]
  socket("/live", Phoenix.LiveView.Socket, websocket: [connect_info: [session: @session]])
  plug(Plug.Static, at: "/", from: :lab, only: ~w(assets))
  plug(Plug.Static, at: "/fonts", from: {:lab, "priv/fonts"}, only: ~w(inter))
  plug(Plug.RequestId)
  plug(Plug.Parsers, parsers: [:urlencoded, :multipart], length: 3_000_000)
  plug(Plug.Session, @session)
  plug(LabWeb.Router)
end

defmodule LabWeb.ErrorHTML do
  def render(template, _), do: Phoenix.Controller.status_message_from_template(template)
end
