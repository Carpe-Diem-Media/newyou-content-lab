import Config
config :lab, Lab.Repo, socket_dir: System.get_env("LAB_SOCKET", "/nonexistent/content_lab")
