defmodule LabWeb.DeskLive do
  use LabWeb, :live_view
  alias LabWeb.Desk.Data

  def mount(_params, _session, socket) do
    {:ok,
     assign(socket, search: "", state_filter: "all", page: 1, draft_page: 1, form_error: nil)}
  end

  def handle_params(params, _uri, socket) do
    page =
      case Integer.parse(params["page"] || "1") do
        {number, ""} -> number
        _ -> 1
      end

    {:noreply, refresh(assign(socket, page: page))}
  end

  def handle_event("filter", params, socket) do
    {:noreply,
     socket
     |> assign(search: params["search"] || "", state_filter: params["state"] || "all", page: 1)
     |> refresh()}
  end

  def handle_event("page", %{"number" => number}, socket) do
    page =
      case Integer.parse(number) do
        {n, ""} -> n
        _ -> 1
      end

    {:noreply, socket |> assign(page: page) |> refresh()}
  end

  def handle_event("draft_page", %{"number" => number}, socket) do
    page =
      case Integer.parse(number) do
        {n, ""} -> n
        _ -> 1
      end

    {:noreply, socket |> assign(draft_page: page) |> refresh()}
  end

  def handle_event("create", %{"article" => params}, socket) do
    risk = if params["risk"] == "elevated", do: :elevated, else: :low

    case Lab.Content.create(
           socket.assigns.actor,
           params["title"] || "",
           risk,
           if(params["kind"] == "education", do: :education, else: :article)
         ) do
      {:ok, article} ->
        {:noreply, push_navigate(socket, to: "/edit/#{article.id}")}

      {:error, _} ->
        {:noreply,
         assign(socket,
           form_error:
             t(
               socket.assigns.lang,
               "Could not create the article. Check the title and your access.",
               "Die artikel kon nie geskep word nie. Gaan die titel en jou toegang na."
             )
         )}
    end
  end

  defp refresh(socket) do
    actor = socket.assigns.actor
    articles = Lab.Content.list(actor)
    rows = Data.rows(actor)

    selected =
      case socket.assigns.live_action do
        :queue ->
          Enum.filter(rows, &Data.assigned?(actor, &1))

        :calendar ->
          Enum.filter(rows, &(&1.summary.state == :scheduled))
          |> Enum.sort_by(& &1.summary.due_at, DateTime)

        :history ->
          []

        _ ->
          rows
      end

    selected = Data.filter(selected, socket.assigns.search, socket.assigns.state_filter)

    history =
      for article <- articles,
          event <- Lab.Publishing.history(actor, article.id),
          do: %{article: article, event: event}

    history = Enum.sort_by(history, & &1.event.inserted_at, {:desc, DateTime})

    history =
      Enum.filter(history, fn row ->
        String.contains?(
          String.downcase(row.article.title),
          String.downcase(String.trim(socket.assigns.search))
        )
      end)

    items = if socket.assigns.live_action == :history, do: history, else: selected

    assign(socket,
      articles: articles,
      drafts: Data.page(articles, socket.assigns.draft_page),
      rows: rows,
      result: Data.page(items, socket.assigns.page)
    )
  end

  defp title(:overview, l), do: t(l, "Editorial overview", "Redaksionele oorsig")
  defp title(:library, l), do: t(l, "Article library", "Artikelbiblioteek")
  defp title(:queue, l), do: t(l, "Your review queue", "Jou hersieningslys")
  defp title(:calendar, l), do: t(l, "Publication calendar", "Publikasiekalender")
  defp title(:history, l), do: t(l, "Publication history", "Publikasiegeskiedenis")

  defp label(value, lang) do
    translations = %{
      submitted: {"Submitted", "Ingedien"},
      approved: {"Approved", "Goedgekeur"},
      rejected: {"Rejected", "Afgekeur"},
      changes_requested: {"Changes requested", "Veranderinge versoek"},
      scheduled: {"Scheduled", "Geskeduleer"},
      published: {"Published", "Gepubliseer"},
      withdrawn: {"Withdrawn", "Teruggetrek"},
      superseded: {"Superseded", "Vervang"},
      failed: {"Failed", "Misluk"},
      stale: {"Outdated", "Verouderd"},
      approve: {"Approved", "Goedgekeur"},
      reject: {"Rejected", "Afgekeur"},
      request_changes: {"Changes requested", "Veranderinge versoek"},
      correction: {"Correction", "Regstelling"},
      withdrawal: {"Withdrawal", "Terugtrekking"}
    }

    {en, af} =
      Map.get(
        translations,
        value,
        {to_string(value) |> String.replace("_", " ") |> String.capitalize(),
         to_string(value) |> String.replace("_", " ") |> String.capitalize()}
      )

    t(lang, en, af)
  end

  defp stamp(nil), do: "—"
  defp stamp(value), do: Calendar.strftime(value, "%d %b %Y %H:%M UTC")

  def render(assigns) do
    ~H"""
    <div class="desk stack">
      <header class="page-head desk-head">
        <div>
          <h1>{title(@live_action, @lang)}</h1><p class="muted">
            {t(
              @lang,
              "Manage articles and follow their progress.",
              "Bestuur artikels en volg hul vordering."
            )}
          </p>
        </div>
        <a :if={@live_action != :library} class="btn" href="/library">{t(
          @lang,
          "Open library",
          "Maak biblioteek oop"
        )}</a>
      </header>
      <section
        :if={@live_action == :overview}
        class="desk-overview"
        aria-label={t(@lang, "Overview", "Oorsig")}
      >
        <a href="/library"><strong>{length(@articles)}</strong><span>{t(@lang, "Articles", "Artikels")}</span></a>
        <a href="/queue"><strong>{Enum.count(@rows, &Data.assigned?(@actor, &1))}</strong><span>{t(
          @lang,
          "Assigned to you",
          "Aan jou toegewys"
        )}</span></a>
        <a href="/calendar"><strong>{Enum.count(@rows, &(&1.summary.state == :scheduled))}</strong><span>{t(
          @lang,
          "Scheduled",
          "Geskeduleer"
        )}</span></a>
      </section>
      <section :if={@live_action == :library and @actor.role == :editor} class="desk-create panel">
        <h2>{t(@lang, "New article", "Nuwe artikel")}</h2>
        <form phx-submit="create" class="desk-create-form">
          <label>{t(@lang, "Title", "Titel")}<input name="article[title]" required maxlength="255" /></label>
          <label>{t(@lang, "Type", "Soort")}<select name="article[kind]"><option value="article">
            {t(@lang, "Article", "Artikel")}
          </option><option value="education">{t(@lang, "Education", "Opvoeding")}</option></select></label>
          <label>{t(@lang, "Risk", "Risiko")}<select name="article[risk]"><option value="low">
            {t(@lang, "Low", "Laag")}
          </option><option value="elevated">{t(@lang, "Elevated", "Verhoog")}</option></select></label>
          <button type="submit" class="btn primary">{t(@lang, "Create article", "Skep artikel")}</button>
        </form><p :if={@form_error} role="alert">{@form_error}</p>
      </section>
      <section :if={@live_action == :library} class="desk-drafts">
        <h2>{t(@lang, "Drafts", "Konsepte")}</h2>
        <p :if={@articles == []} class="empty">
          {t(@lang, "No articles yet.", "Nog geen artikels nie.")}
        </p>
        <ul>
          <li :for={article <- @drafts.entries}>
            <a href={"/edit/#{article.id}"}>{article.title}</a><span class="muted">{t(
              @lang,
              "Revision",
              "Hersiening"
            )} {article.revision}</span>
          </li>
        </ul>
        <nav
          :if={@drafts.pages > 1}
          class="desk-pagination"
          aria-label={t(@lang, "Draft pages", "Konsepbladsye")}
        >
          <button
            class="btn"
            phx-click="draft_page"
            phx-value-number={@drafts.page - 1}
            disabled={@drafts.page == 1}
          >{t(@lang, "Previous", "Vorige")}</button>
          <span>{@drafts.page} / {@drafts.pages}</span>
          <button
            class="btn"
            phx-click="draft_page"
            phx-value-number={@drafts.page + 1}
            disabled={@drafts.page == @drafts.pages}
          >{t(@lang, "Next", "Volgende")}</button>
        </nav>
      </section>
      <section class="desk-list">
        <div class="desk-list-head">
          <h2>
            {if @live_action == :history,
              do: t(@lang, "Events", "Gebeure"),
              else: t(@lang, "Versions", "Weergawes")}
          </h2>
          <form phx-change="filter" phx-submit="filter" class="desk-filters">
            <label>{t(@lang, "Search", "Soek")}<input
              type="search"
              name="search"
              value={@search}
              phx-debounce="300"
            /></label>
            <label :if={@live_action not in [:history, :calendar]}>{t(@lang, "Status", "Status")}
            <select name="state">
              <option value="all" selected={@state_filter == "all"}>
                {t(@lang, "All statuses", "Alle statusse")}
              </option>
              <option
                :for={
                  state <- [
                    :submitted,
                    :approved,
                    :rejected,
                    :changes_requested,
                    :scheduled,
                    :published,
                    :withdrawn,
                    :superseded,
                    :failed,
                    :stale
                  ]
                }
                value={state}
                selected={@state_filter == to_string(state)}
              >
                {label(state, @lang)}
              </option>
            </select></label><button type="submit" class="btn">{t(@lang, "Apply", "Pas toe")}</button>
          </form>
        </div>
        <p :if={@result.entries == []} class="empty">
          {t(@lang, "No matching items.", "Geen ooreenstemmende items nie.")}
        </p>
        <ul :if={@live_action == :history} class="desk-rows">
          <li :for={row <- @result.entries}>
            <div>
              <a href={"/versions/#{row.event.version_id}"}>{row.article.title}</a><p>
                {label(row.event.kind, @lang)}
                <span :if={row.event.reason}>: {row.event.reason}</span>
              </p>
            </div><time>{stamp(row.event.inserted_at)}</time>
          </li>
        </ul>
        <ul :if={@live_action != :history} class="desk-rows">
          <li :for={row <- @result.entries}>
            <div>
              <a href={"/versions/#{row.version.id}"}>{row.version.title}</a><p class="muted">
                {t(@lang, "Revision", "Hersiening")} {row.version.revision}
                <span :if={row.summary.due_at}> / {stamp(row.summary.due_at)}</span>
              </p><p class="desk-locales">
                EN: {if "en" in row.summary.approvals,
                  do: t(@lang, "approved", "goedgekeur"),
                  else: t(@lang, "pending", "hangend")} / AF: {if "af" in row.summary.approvals,
                  do: t(@lang, "approved", "goedgekeur"),
                  else: t(@lang, "pending", "hangend")}
              </p>
            </div><div class="desk-row-actions">
              <span class="badge" data-state={row.summary.state}>{label(row.summary.state, @lang)}</span><a
                :if={row.summary.state == :published}
                href={"/read/#{row.article.id}"}
              >{t(@lang, "Read", "Lees")}</a>
            </div>
          </li>
        </ul>
        <nav
          :if={@result.pages > 1}
          class="desk-pagination"
          aria-label={t(@lang, "Pagination", "Bladsynavigasie")}
        >
          <button
            class="btn"
            phx-click="page"
            phx-value-number={@result.page - 1}
            disabled={@result.page == 1}
          >{t(@lang, "Previous", "Vorige")}</button><span>{@result.page} / {@result.pages}</span><button
            class="btn"
            phx-click="page"
            phx-value-number={@result.page + 1}
            disabled={@result.page == @result.pages}
          >{t(@lang, "Next", "Volgende")}</button>
        </nav>
      </section>
    </div>
    """
  end
end
