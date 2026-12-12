defmodule LabWeb.Layouts do
  use Phoenix.Component
  import LabWeb.UI

  def root(assigns) do
    ~H"""
    <!DOCTYPE html>
    <html lang={Plug.Conn.get_session(@conn, :lang) || "en"}>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <meta name="csrf-token" content={Plug.CSRFProtection.get_csrf_token()} />
        <title>Folio | Content &amp; Publishing Lab</title>
        <link rel="stylesheet" href="/assets/app.css" />
        <script defer src="/assets/app.js">
        </script>
      </head>
      <body>{@inner_content}</body>
    </html>
    """
  end

  alias LabWeb.Admin

  def app(assigns) do
    assigns =
      assign(assigns,
        staff: Lab.Actor.staff?(assigns.actor),
        active: Admin.tab(assigns.live_action, Map.get(assigns, :origin, "/library"))
      )

    ~H"""
    <div id="folio" phx-hook="Shell" class={if @staff, do: "admin-shell", else: "reader-shell"}>
      <a class="skip" href="#workspace">{t(@lang, "Skip to content", "Gaan na inhoud")}</a>
      <aside :if={@staff} class="rail">
        <.navigation area={@area} lang={@lang} id="global-nav" />
        <button
          type="button"
          id="collapse"
          aria-expanded="true"
          aria-controls="global-nav"
          aria-label={t(@lang, "Toggle sidebar", "Wissel sybalk")}
        >
          <Admin.icon name="collapse" /><span>{t(@lang, "Collapse menu", "Vou kieslys in")}</span>
        </button>
      </aside>
      <dialog
        :if={@staff}
        id="mobile-nav"
        aria-label={t(@lang, "Workspace menu", "Werkruimtekieslys")}
      >
        <button id="menu-close" autofocus aria-label={t(@lang, "Close menu", "Sluit kieslys")}><Admin.icon name="close" /></button>
        <.navigation area={@area} lang={@lang} id="drawer-nav" />
      </dialog>
      <div class="surface">
        <header class="shell">
          <div class="mast">
            <button
              :if={@staff}
              id="menu-trigger"
              aria-controls="mobile-nav"
              aria-expanded="false"
              aria-label={t(@lang, "Open menu", "Maak kieslys oop")}
            ><Admin.icon name="menu" /></button>
            <strong class="workspace-name">{if @staff,
              do: Admin.area_name(@area, @lang),
              else: "Folio"}</strong>
            <form :if={@staff} action="/library" method="get" class="global-search" role="search">
              <Admin.icon name="search" />
              <input
                type="search"
                name="search"
                aria-keyshortcuts="Control+/ Meta+/"
                maxlength="120"
                aria-label={t(@lang, "Search content", "Soek inhoud")}
                placeholder={t(@lang, "Search content", "Soek inhoud")}
              />
              <kbd>Ctrl + /</kbd>
            </form>
            <details id="account">
              <summary>
                <span class="avatar" aria-hidden="true">{String.first(role_name(@actor.role, @lang))}</span>
                <span class="role-label">{role_name(@actor.role, @lang)}</span><span class="lang-label">{String.upcase(
                  @lang
                )}</span><Admin.icon name="down" />
              </summary>
              <form action="/session" method="post" class="switcher stack">
                <input type="hidden" name="_csrf_token" value={Plug.CSRFProtection.get_csrf_token()} />
                <input type="hidden" name="return" value={@return_path} />
                <input
                  :if={@live_action in [:edit, :version]}
                  type="hidden"
                  name="from"
                  value={@origin}
                />
                <label for="role">{t(@lang, "Demo role", "Demorol")}</label>
                <select name="role" id="role">
                  <option
                    :for={role <- Lab.Actor.choices()}
                    value={role}
                    selected={@actor.role == role}
                  >
                    {role_name(role, @lang)}
                  </option>
                </select>
                <label for="language">{t(@lang, "Interface language", "Koppelvlaktaal")}</label>
                <select id="language" name="lang"><option value="en" selected={@lang == "en"}>
                  English
                </option><option value="af" selected={@lang == "af"}>Afrikaans</option></select>
                <button class="btn primary">{t(@lang, "Switch", "Wissel")}</button>
                <small>{t(
                  @lang,
                  "Local experiment with synthetic accounts.",
                  "Plaaslike eksperiment met sintetiese rekeninge."
                )}</small>
              </form>
            </details>
          </div>
          <nav
            :if={@staff && @area == "content"}
            class="tabs"
            id="content-tabs"
            aria-label={t(@lang, "Content navigation", "Inhoudnavigasie")}
          >
            <a
              :for={{key, path, en, af} <- Admin.tabs()}
              href={path}
              aria-current={if @active == key, do: "page"}
            >{t(@lang, en, af)}</a>
          </nav>
        </header>
        <main id="workspace" tabindex="-1">
          <div
            :for={key <- [:error, :info]}
            :if={Phoenix.Flash.get(@flash, key)}
            class={"notice #{key}"}
            role="status"
          >
            {Phoenix.Flash.get(@flash, key)}
          </div>
          {@inner_content}
        </main>
      </div>
    </div>
    """
  end

  defp navigation(assigns) do
    ~H"""
    <a href="/" class="brand" aria-label="Folio">
      <svg width="31" height="34" viewBox="0 0 32 34" fill="none" aria-hidden="true">
        <path d="M3 4Q19 4 16 21Q2 19 3 4Z" fill="currentColor" />
        <path d="M30 1Q30 15 18 18Q16 5 30 1Z" fill="currentColor" />
        <path d="M29 17Q28 29 16 29Q17 19 29 17Z" fill="currentColor" />
        <path d="M16 18L15 32" stroke="currentColor" stroke-width="2.5" />
      </svg><span>Folio</span>
    </a>
    <nav id={@id} aria-label={t(@lang, "Global navigation", "Hoofkieslys")}>
      <a
        :for={{key, en, af} <- Admin.areas()}
        href={if key == "content", do: "/", else: "/workspace/" <> key}
        title={t(@lang, en, af)}
        aria-current={if key == @area, do: "page"}
      >
        <Admin.icon name={key} /><span>{t(@lang, en, af)}</span><small :if={key != "content"}>Demo</small>
      </a>
    </nav>
    <div class="rail-note">
      {t(@lang, "Local publishing lab", "Plaaslike publikasielaboratorium")}
    </div>
    """
  end

  defp role_name(role, l) do
    {a, b} =
      Map.fetch!(
        %{
          editor: {"Editor", "Redakteur"},
          reviewer_en: {"English reviewer", "Engelse beoordelaar"},
          reviewer_af: {"Afrikaans reviewer", "Afrikaanse beoordelaar"},
          approver: {"Risk approver", "Risikogoedkeurder"},
          publisher: {"Publisher", "Uitgewer"},
          participant: {"Participant", "Deelnemer"},
          revoked: {"Revoked participant", "Herroepe deelnemer"},
          guest: {"Guest", "Gas"}
        },
        role
      )

    t(l, a, b)
  end
end
