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

  def app(assigns) do
    ~H"""
    <a class="skip" href="#workspace">{t(@lang, "Skip to content", "Gaan na inhoud")}</a>
    <header class="shell">
      <div class="wrap mast">
        <a href={if Lab.Actor.staff?(@actor), do: "/", else: "/reading"} class="brand">
          <svg viewBox="0 0 32 32" width="32" height="32" aria-hidden="true"><path
            d="M2 4h12l3 3h13v21H2z"
            fill="currentColor"
          /><path d="M8 12h16M8 17h12M8 22h7" stroke="var(--panel)" stroke-width="2.5" /></svg>
          Folio <span>{t(@lang, "Publishing lab", "Publikasielaboratorium")}</span>
        </a>
        <form action="/session" method="post" class="switcher row">
          <input type="hidden" name="_csrf_token" value={Plug.CSRFProtection.get_csrf_token()} />
          <input type="hidden" name="return" value={@return_path} />
          <label for="role">{t(@lang, "Demo role", "Demorol")}</label>
          <select name="role" id="role">
            <option :for={role <- Lab.Actor.choices()} value={role} selected={@actor.role == role}>
              {role_name(role, @lang)}
            </option>
          </select>
          <select aria-label={t(@lang, "Interface language", "Koppelvlaktaal")} name="lang">
            <option value="en" selected={@lang == "en"}>EN</option>
            <option value="af" selected={@lang == "af"}>AF</option>
          </select>
          <button class="btn" type="submit">{t(@lang, "Switch", "Wissel")}</button>
        </form>
      </div>
      <nav
        :if={Lab.Actor.staff?(@actor)}
        class="wrap tabs"
        aria-label={t(@lang, "Workspace", "Werkruimte")}
      >
        <a
          :for={{key, path, en, af} <- navigation()}
          href={path}
          aria-current={if @live_action == key, do: "page"}
        >{t(@lang, en, af)}</a>
      </nav>
    </header>
    <main id="workspace" class="wrap">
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
    <footer class="wrap">
      {t(
        @lang,
        "Local experiment. Synthetic records only. Role switching simulates access.",
        "Plaaslike eksperiment. Slegs sintetiese rekords. Rolwisseling simuleer toegang."
      )}
    </footer>
    """
  end

  defp navigation do
    [
      {:overview, "/", "Overview", "Oorsig"},
      {:library, "/library", "Library", "Biblioteek"},
      {:queue, "/queue", "Work queue", "Werklys"},
      {:calendar, "/calendar", "Calendar", "Kalender"},
      {:history, "/history", "History", "Geskiedenis"},
      {:media, "/media", "Media", "Media"}
    ]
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
