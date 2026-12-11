defmodule LabWeb.WorkspaceLive do
  use LabWeb, :live_view
  alias LabWeb.Admin

  def mount(_params, _, socket) do
    area = socket.assigns.area

    if (area == "content" and socket.assigns.live_action == :demo) or !Admin.area_name(area, "en"),
      do: {:ok, redirect(socket, to: "/")},
      else: {:ok, socket}
  end

  def render(assigns) do
    ~H"""
    <div class="demo stack">
      <h1>
        {if @live_action == :settings,
          do: t(@lang, "Content settings", "Inhoudinstellings"),
          else: Admin.area_name(@area, @lang)}
      </h1>
      <p class="muted">
        {t(
          @lang,
          "Navigation demo only. Content is the working section of this lab.",
          "Slegs ’n navigasiedemo. Inhoud is die werkende afdeling van die laboratorium."
        )}
      </p>
      <section class="panel stack">
        <h2>{t(@lang, "Content workspace", "Inhoudwerkruimte")}</h2>
        <div class="shortcut-grid">
          <a
            :for={{key, path, en, af} <- Admin.tabs()}
            :if={key in [:library, :queue, :calendar]}
            href={path}
          >
            <Admin.icon name={%{library: "content", queue: "work", calendar: "community"}[key]} />
            <strong>{t(@lang, en, af)}</strong>
            <span>{case key do
              :library -> t(@lang, "Browse posts and pages", "Blaai deur plasings en bladsye")
              :queue -> t(@lang, "Find work assigned to your role", "Vind werk vir jou rol")
              :calendar -> t(@lang, "Check scheduled releases", "Sien geskeduleerde publikasies")
            end}</span>
          </a>
        </div>
      </section>
    </div>
    """
  end
end
