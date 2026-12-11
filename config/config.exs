import Config

config :lab,
  ecto_repos: [Lab.Repo],
  ash_domains: [Lab.Content, Lab.Publishing, Lab.Media],
  env: config_env()

config :lab, Lab.Repo,
  database: "lab_#{config_env()}",
  username: "lab",
  pool_size: 8,
  socket_dir: Path.expand("../.lab/#{config_env()}/socket", __DIR__),
  show_sensitive_data_on_connection_error: false

config :logger, level: :warning
config :ash, :validate_domain_resource_inclusion?, true
config :phoenix, :json_library, Jason
config :phoenix, :plug_init_mode, :runtime

config :lab, LabWeb.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  http: [ip: {127, 0, 0, 1}, port: 4357],
  pubsub_server: Lab.PubSub,
  live_view: [signing_salt: "lab-local"],
  render_errors: [formats: [html: LabWeb.ErrorHTML], layout: false],
  secret_key_base: Base.encode64(:crypto.strong_rand_bytes(64))

config :esbuild,
  version: "0.27.3",
  lab: [
    args: ~w(js/app.js --bundle --target=es2022 --outdir=../priv/static/assets),
    cd: Path.expand("../assets", __DIR__),
    env: %{"NODE_PATH" => Path.expand("../deps", __DIR__)}
  ]

config :tailwind,
  version: "4.2.1",
  lab: [
    args: ~w(--input=assets/css/app.css --output=priv/static/assets/app.css),
    cd: Path.expand("..", __DIR__)
  ]

config :ash, default_string_length_count: :codepoints
