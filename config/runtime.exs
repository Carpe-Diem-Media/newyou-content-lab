import Config
config :lab, Lab.Repo, socket_dir: System.get_env("LAB_SOCKET", "/nonexistent/content_lab")

if config_env() == :test do
  config :lab, LabWeb.Endpoint, http: [ip: {127, 0, 0, 1}, port: 4358]
end
