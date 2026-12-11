defmodule LabWeb.Admin do
  use Phoenix.Component
  import LabWeb.UI

  @areas [
    {"command", "Command Centre", "Beheersentrum"},
    {"work", "Work", "Werk"},
    {"people", "People", "Mense"},
    {"content", "Content", "Inhoud"},
    {"health", "Health & Plans", "Gesondheid en planne"},
    {"programmes", "Programmes", "Programme"},
    {"commerce", "Commerce", "Handel"},
    {"community", "Community & Events", "Gemeenskap en geleenthede"},
    {"communications", "Communications", "Kommunikasie"},
    {"analytics", "Analytics", "Ontleding"},
    {"platform", "Platform", "Platform"}
  ]
  def areas, do: @areas

  def area_name(key, lang) do
    case List.keyfind(@areas, key, 0) do
      {_, en, af} -> t(lang, en, af)
      nil -> nil
    end
  end

  def tabs,
    do: [
      {:overview, "/", "Overview", "Oorsig"},
      {:posts, "/posts", "Posts", "Plasings"},
      {:pages, "/pages", "Pages", "Bladsye"},
      {:library, "/library", "Library", "Biblioteek"},
      {:media, "/media", "Media", "Media"},
      {:queue, "/queue", "Work Queue", "Werklys"},
      {:calendar, "/calendar", "Calendar", "Kalender"},
      {:settings, "/settings", "Settings", "Instellings"}
    ]

  def origin(path) when is_binary(path) do
    case String.split(path, "?", parts: 2) do
      [base | _] when base in ~w(/ /posts /pages /library /history /queue /calendar) ->
        if byte_size(path) <= 1500 and not String.contains?(path, ["#", "\r", "\n"]),
          do: path,
          else: "/library"

      _ ->
        "/library"
    end
  end

  def origin(_), do: "/library"
  def link(path, from), do: path <> "?" <> URI.encode_query(from: from)

  def tab(action, from) when action in [:edit, :version] do
    base = hd(String.split(from, "?"))
    Enum.find_value(tabs(), :library, fn {key, path, _, _} -> if path == base, do: key end)
  end

  def tab(:history, _), do: :library
  def tab(action, _), do: action

  @paths %{
    "command" => "M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z",
    "work" => "M8 5H5v16h14V5h-3M9 3h6v4H9zM8 14l3 3 5-6",
    "people" =>
      "M15 8a4 4 0 1 1-8 0 4 4 0 0 1 8 0ZM3 21a8 7 0 0 1 16 0M18 5q6 4 0 7M19 15q3 1 3 5",
    "content" => "M3 5h7l2 2h9v13H3zM3 10h18",
    "health" => "M12 20 4 12C-2 4 7 0 12 6c5-6 14-2 8 6zM3 11h5l2-3 3 7 2-4h6",
    "programmes" => "m2 7 10-4 10 4-10 4zM2 12l10 4 10-4M2 17l10 4 10-4",
    "commerce" => "M4 7h16l1 14H3zM8 9V6a4 4 0 1 1 8 0v3",
    "community" => "M4 5h16v16H4zM8 3v5m8-5v5M4 11h16M8 15h2m4 0h2",
    "communications" => "M2 5h20v14H2zM2 6l10 8L22 6",
    "analytics" => "M4 19V9m6 10V4m6 15v-7m5 7H2",
    "platform" => "M3 6h5m4 0h9M3 12h11m4 0h3M3 18h3m4 0h11M8 4h4v4H8zM14 10h4v4h-4zM6 16h4v4H6z",
    "collapse" => "M3 4h18v16H3zM9 4v16m7-11-3 3 3 3",
    "menu" => "M3 5h18M3 12h18M3 19h18",
    "close" => "M5 5l14 14M19 5 5 19",
    "search" => "M17 10a7 7 0 1 1-14 0 7 7 0 0 1 14 0ZM15 15l6 6",
    "plus" => "M12 4v16M4 12h16",
    "list" => "M8 5h13M8 12h13M8 19h13M3 5h1M3 12h1M3 19h1",
    "table" => "M3 4h18v16H3zM3 10h18M3 15h18M10 10v10",
    "file" => "M5 2h9l5 5v15H5zM14 2v6h5M9 12h6m-6 4h6",
    "back" => "M20 12H4m6-6-6 6 6 6",
    "expand" => "M9 3H3v6m12-6h6v6M9 21H3v-6m12 6h6v-6",
    "eye" => "M2 12Q12-4 22 12 12 28 2 12ZM15 12a3 3 0 1 1-6 0 3 3 0 0 1 6 0Z",
    "check" => "M4 12l5 5L20 6",
    "down" => "m6 9 6 6 6-6"
  }
  def icon(assigns) do
    assigns = assign(assigns, :path, Map.fetch!(@paths, assigns.name))

    ~H"""
    <svg
      class="glyph"
      width="20"
      height="20"
      aria-hidden="true"
      viewBox="0 0 24 24"
      fill="none"
      stroke="currentColor"
      stroke-width="1.7"
      stroke-linecap="round"
      stroke-linejoin="round"
    ><path d={@path} /></svg>
    """
  end
end
