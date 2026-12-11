defmodule LabWeb.DeskLive do
  use LabWeb, :live_view
  alias LabWeb.{Admin, Desk.Data}
  alias Lab.{Content, Publishing}
  alias Lab.Publishing.Queue

  @inventory [:overview, :library, :posts, :pages]
  @states ~w(draft submitted approved scheduled published withdrawn changes_requested rejected failed)
  def mount(_, _, socket) do
    if connected?(socket), do: :timer.send_interval(10000, :refresh)
    {:ok, assign(socket, creating: false, form_error: nil, states: @states)}
  end

  def handle_info(:refresh, socket), do: {:noreply, refresh(socket)}

  def handle_params(params, uri, socket) do
    params =
      for k <- ~w(search state view page),
          is_binary(params[k]),
          into: %{},
          do: {k, String.slice(params[k], 0, 120)}

    path = URI.parse(uri).path

    page =
      case Integer.parse(params["page"] || "") do
        {n, ""} when n in 1..100_000 -> n
        _ -> 1
      end

    {:noreply,
     socket
     |> assign(
       search: params["search"] || "",
       state_filter: params["state"] || "all",
       view: if(params["view"] == "list", do: "list", else: "table"),
       page: page,
       base: path,
       query: params,
       origin: url(path, params)
     )
     |> refresh()}
  end

  defp url(base, params) when map_size(params) == 0, do: base
  defp url(base, params), do: base <> "?" <> URI.encode_query(Enum.sort(params))

  defp filter(a, changes) do
    q =
      Map.merge(Map.delete(a.query, "page"), changes)
      |> Map.reject(fn {key, v} ->
        {key, v} in [{"search", ""}, {"state", "all"}, {"view", "table"}, {"page", 1}]
      end)

    url(a.base, q)
  end

  def handle_event("new", _, socket),
    do: {:noreply, assign(socket, creating: !socket.assigns.creating, form_error: nil)}

  def handle_event("filter", %{"search" => term} = params, socket) when is_binary(term) do
    changes = %{"search" => String.trim(term)}

    changes =
      if socket.assigns.live_action == :queue and params["state"] in ["all" | @states],
        do: Map.put(changes, "state", params["state"]),
        else: changes

    {:noreply, push_patch(socket, to: filter(socket.assigns, changes))}
  end

  def handle_event("create", %{"article" => params}, socket) when is_map(params) do
    kind = if params["kind"] == "education", do: :education, else: :article
    risk = if params["risk"] == "elevated", do: :elevated, else: :low

    case Content.create(socket.assigns.actor, params["title"] || "", risk, kind) do
      {:ok, article} ->
        {:noreply,
         push_navigate(socket, to: Admin.link("/edit/#{article.id}", socket.assigns.origin))}

      {:error, _} ->
        {:noreply,
         assign(socket,
           form_error:
             t(
               socket.assigns.lang,
               "Check the title and your access.",
               "Gaan die titel en jou toegang na."
             )
         )}
    end
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp refresh(%{assigns: a} = socket) do
    actor = a.actor
    term = String.downcase(String.trim(a.search))
    matches = fn article -> String.contains?(String.downcase(article.title), term) end

    case a.live_action do
      action when action in @inventory ->
        kind = %{posts: :article, pages: :education}[action]

        rows =
          for item <- Content.list(actor),
              is_nil(kind) or item.kind == kind,
              matches.(item),
              do: current_row(actor, item)

        counts = Map.put(Enum.frequencies_by(rows, & &1.state), "all", length(rows))
        selected = Enum.filter(rows, &(a.state_filter == "all" or &1.state == a.state_filter))
        assign(socket, inventory: true, counts: counts, result: Data.page(selected, a.page))

      :history ->
        rows =
          for item <- Content.list(actor),
              matches.(item),
              event <- Publishing.history(actor, item.id),
              do: %{title: item.title, event: event}

        assign(socket,
          inventory: false,
          counts: %{},
          result: Data.page(Enum.sort_by(rows, & &1.event.inserted_at, {:desc, DateTime}), a.page)
        )

      view ->
        query = Queue.query(actor, view, a.search, a.state_filter)
        {:ok, page} = Queue.page(query, actor, a.page)

        rows =
          Enum.map(page.results, fn v ->
            %{
              article: v,
              version: v,
              state: to_string(v.state),
              approvals: v.approvals,
              due: v.due_at,
              modified: v.inserted_at
            }
          end)

        assign(socket,
          inventory: false,
          counts: %{},
          result: %{
            entries: rows,
            page: div(page.offset, 12) + 1,
            pages: max(1, div(page.count + 11, 12)),
            total: page.count
          }
        )
    end
  end

  # One row per conceptual item. An older live release can coexist with a newer draft.
  defp current_row(actor, item) do
    version = List.first(Content.versions(actor, item.id))

    summary =
      if version && version.revision == item.revision,
        do: Publishing.summary(actor, version.id),
        else: %{state: :draft, approvals: [], due_at: nil}

    live = if summary.state != :published && version, do: Publishing.active(actor, item.id)

    %{
      article: item,
      version: version,
      state: to_string(summary.state),
      approvals: summary.approvals,
      modified: item.updated_at,
      due: summary.due_at,
      live:
        case live do
          {:ok, v} -> v.id
          _ -> nil
        end
    }
  end

  defp title(:overview, l), do: t(l, "Content overview", "Inhoudoorsig")
  defp title(:library, l), do: t(l, "Content library", "Inhoudbiblioteek")
  defp title(:posts, l), do: t(l, "Posts", "Plasings")
  defp title(:pages, l), do: t(l, "Pages", "Bladsye")
  defp title(:queue, l), do: t(l, "Work Queue", "Werklys")
  defp title(:calendar, l), do: t(l, "Editorial calendar", "Redaksionele kalender")
  defp title(:history, l), do: t(l, "Publication history", "Publikasiegeskiedenis")

  defp description(:overview, l),
    do:
      t(
        l,
        "Follow the latest edits and releases across your library.",
        "Volg die jongste wysigings en publikasies in jou biblioteek."
      )

  defp description(:posts, l),
    do: t(l, "Articles in your content library.", "Artikels in jou inhoudbiblioteek.")

  defp description(:pages, l),
    do:
      t(
        l,
        "Educational content from the same library, shown as pages.",
        "Opvoedkundige inhoud uit dieselfde biblioteek, as bladsye gewys."
      )

  defp description(:library, l),
    do:
      t(
        l,
        "Latest revision of each post and page.",
        "Jongste weergawe van elke plasing en bladsy."
      )

  defp description(:queue, l),
    do:
      t(
        l,
        "Items that need action from your current role.",
        "Items wat jou huidige rol se aandag verg."
      )

  defp description(:calendar, l),
    do:
      t(
        l,
        "Upcoming releases in UTC, earliest first.",
        "Komende publikasies in UTC, vroegste eerste."
      )

  defp description(:history, l),
    do:
      t(
        l,
        "Decisions and releases by exact version.",
        "Besluite en publikasies volgens presiese weergawe."
      )

  defp label("all", l), do: t(l, "All", "Alles")
  defp label("draft", l), do: t(l, "Draft", "Konsep")
  defp label("submitted", l), do: t(l, "In review", "In beoordeling")
  defp label(key, l) when is_binary(key), do: label(String.to_existing_atom(key), l)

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

  defp locale(row, code, l) do
    cond do
      Map.get(row.article, code) == [] -> t(l, "Missing", "Ontbreek")
      Atom.to_string(code) in row.approvals -> t(l, "Approved", "Goedgekeur")
      row.state == "draft" -> t(l, "Draft", "Konsep")
      true -> t(l, "Pending", "Hangende")
    end
  end

  defp target(row, from) do
    cond do
      row.state == "draft" -> Admin.link("/edit/#{row.article.id}", from)
      row.version -> Admin.link("/versions/#{row.version.id}", from)
      true -> Admin.link("/edit/#{row.article.id}", from)
    end
  end

  def render(assigns) do
    ~H"""
    <div class="desk stack">
      <header class="page-head">
        <div>
          <h1>{title(@live_action, @lang)}</h1><p class="muted">{description(@live_action, @lang)}</p>
        </div>
        <div class="row">
          <a :if={@live_action in [:library, :overview]} href="/history" class="btn">{t(
            @lang,
            "History",
            "Geskiedenis"
          )}</a>
          <button
            :if={@inventory && @actor.role == :editor}
            id="new-content"
            class="btn primary"
            phx-click="new"
            aria-expanded={to_string(@creating)}
          >
            <Admin.icon name={if @creating, do: "close", else: "plus"} />{if @creating,
              do: t(@lang, "Cancel", "Kanselleer"),
              else: t(@lang, "New content", "Nuwe inhoud")}
          </button>
        </div>
      </header>
      <form
        :if={@creating && @actor.role == :editor}
        class="panel desk-create-form"
        phx-submit="create"
      >
        <label>{t(@lang, "Title", "Titel")}<input required name="article[title]" maxlength="255" /></label>
        <label>{t(@lang, "Type", "Soort")}<select name="article[kind]"><option value="article">
          {t(@lang, "Post / Article", "Plasing / Artikel")}
        </option><option value="education" selected={@live_action == :pages}>
          {t(@lang, "Page / Education", "Bladsy / Opvoeding")}
        </option></select></label>
        <label>{t(@lang, "Risk", "Risiko")}<select name="article[risk]"><option value="low">
          {t(@lang, "Low", "Laag")}
        </option><option value="elevated">{t(@lang, "Elevated", "Verhoog")}</option></select></label>
        <button class="btn primary">{t(@lang, "Create draft", "Skep konsep")}</button><p
          :if={@form_error}
          role="alert"
        >
          {@form_error}
        </p>
      </form>
      <section :if={@live_action == :overview} class="overview-bar" aria-label="Content totals">
        <a
          :for={key <- ~w(all draft submitted scheduled published)}
          href={if key == "all", do: "/library", else: "/library?state=" <> key}
        >
          <span>{if key == "all", do: t(@lang, "Library", "Biblioteek"), else: label(key, @lang)}</span>
          <strong>{Map.get(@counts, key, 0)}</strong>
        </a>
      </section>
      <div class="inventory">
        <nav
          :if={@inventory && @live_action != :overview}
          class="state-nav"
          aria-label={t(@lang, "Status", "Status")}
        >
          <.link
            :for={key <- ["all" | @states]}
            :if={
              key in ~w(all draft submitted approved scheduled published withdrawn) ||
                Map.has_key?(@counts, key)
            }
            patch={filter(assigns, %{"state" => key})}
            aria-current={if @state_filter == key, do: "page"}
          >
            {label(key, @lang)} <span>{Map.get(@counts, key, 0)}</span>
          </.link>
        </nav>
        <div class="list-tools">
          <h2 :if={@live_action == :overview}>{t(@lang, "Recently edited", "Onlangs gewysig")}</h2>
          <form phx-submit="filter" class="filters" role="search">
            <input
              type="search"
              aria-label={t(@lang, "Search by title", "Soek volgens titel")}
              placeholder={t(@lang, "Search by title", "Soek volgens titel")}
              name="search"
              value={@search}
              maxlength="120"
            />
            <select :if={@live_action == :queue} name="state" aria-label="Status">
              <option
                :for={key <- ~w(all submitted approved failed rejected changes_requested)}
                value={key}
                selected={@state_filter == key}
              >
                {label(key, @lang)}
              </option>
            </select>
            <button class="btn">{t(@lang, "Search", "Soek")}</button>
            <.link :if={@search != "" || @state_filter != "all"} patch={@base}>{t(
              @lang,
              "Clear",
              "Vee uit"
            )}</.link>
          </form>
          <div class="row">
            <span class="muted">{@result.total} {t(@lang, "items", "items")}</span>
            <div :if={@live_action != :history} class="segmented">
              <.link
                :for={mode <- ~w(table list)}
                patch={filter(assigns, %{"view" => mode})}
                aria-label={
                  if mode == "table",
                    do: t(@lang, "Table view", "Tabelaansig"),
                    else: t(@lang, "List view", "Lysaansig")
                }
                aria-current={if @view == mode, do: "true"}
              ><Admin.icon name={mode} /></.link>
            </div>
          </div>
        </div>
        <p :if={@result.entries == []} class="empty">
          {cond do
            @search != "" || @state_filter != "all" ->
              t(@lang, "No matching items.", "Geen ooreenstemmende items nie.")

            @live_action == :queue ->
              t(@lang, "No work is waiting for this role.", "Geen werk wag vir hierdie rol nie.")

            @live_action == :calendar ->
              t(@lang, "No upcoming releases.", "Geen komende publikasies nie.")

            @live_action == :pages ->
              t(@lang, "No educational pages yet.", "Nog geen opvoedkundige bladsye nie.")

            true ->
              t(@lang, "No items yet.", "Nog geen items nie.")
          end}
        </p>
        <ul :if={@live_action == :history} class="history-list">
          <li :for={row <- @result.entries}>
            <div>
              <a href={Admin.link("/versions/#{row.event.version_id}", @origin)}>{row.title}</a>
              <p>{label(row.event.kind, @lang)} / {row.event.actor_id} {row.event.reason}</p>
            </div>
            <time>{stamp(row.event.inserted_at)}</time>
          </li>
        </ul>
        <table
          :if={@live_action != :history && @result.entries != []}
          class={"records #{@view}"}
          aria-label={title(@live_action, @lang)}
        >
          <thead>
            <tr>
              <th>{t(@lang, "Title", "Titel")}</th><th>Status</th><th>
                {t(@lang, "Languages", "Tale")}
              </th><th>{t(@lang, "Editor", "Redakteur")}</th><th>
                {cond do
                  @live_action == :calendar -> t(@lang, "Release (UTC)", "Publikasie (UTC)")
                  @live_action == :queue -> t(@lang, "Submitted", "Ingedien")
                  true -> t(@lang, "Modified", "Gewysig")
                end}
              </th><th>{t(@lang, "Actions", "Aksies")}</th>
            </tr>
          </thead>
          <tbody>
            <tr :for={r <- @result.entries}>
              <th scope="row">
                <div class="item-title">
                  <Admin.icon name="file" /><div>
                    <a href={target(r, @origin)}>{r.article.title}</a>
                    <small>
                      {t(@lang, "Revision", "Hersiening")} {r.article.revision}
                      <a :if={r[:live]} href={Admin.link("/versions/#{r.live}", @origin)}>{t(
                        @lang,
                        "Live version",
                        "Gepubliseerde weergawe"
                      )}</a>
                    </small>
                  </div>
                </div>
              </th>
              <td><span class="badge" data-state={r.state}>{label(r.state, @lang)}</span></td>
              <td>
                <div class="language-pair">
                  <span
                    :for={code <- [:en, :af]}
                    title={locale(r, code, @lang)}
                    class={
                      cond do
                        Map.get(r.article, code) == [] -> "missing"
                        Atom.to_string(code) in r.approvals -> "checked"
                        true -> "pending"
                      end
                    }
                  >
                    {String.upcase(to_string(code))}
                    <span class="visually-hidden">{locale(r, code, @lang)}</span>
                    <Admin.icon :if={Atom.to_string(code) in r.approvals} name="check" /><span :if={
                      Map.get(r.article, code) == []
                    }>–</span>
                  </span>
                </div>
              </td>
              <td class="editor-cell">
                <span class="avatar" aria-hidden="true">{String.upcase(String.first(r.article.author_id))}</span>{String.capitalize(
                  r.article.author_id
                )}
              </td>
              <td><time>{stamp(if @live_action == :calendar, do: r.due, else: r.modified)}</time></td>
              <td>
                <div class="actions">
                  <a
                    :if={@inventory && @actor.role == :editor}
                    href={Admin.link("/edit/#{r.article.id}", @origin)}
                  >{t(@lang, "Edit", "Wysig")}</a>
                  <a :if={r.version} href={Admin.link("/versions/#{r.version.id}", @origin)}>{cond do
                    r.state == "submitted" && @actor.role in [:reviewer_en, :reviewer_af, :approver] ->
                      t(@lang, "Review", "Beoordeel")

                    r.state == "approved" && @actor.role == :publisher ->
                      t(@lang, "Release options", "Publikasie-opsies")

                    r.state == "scheduled" && @actor.role == :publisher ->
                      t(@lang, "Reschedule", "Herskeduleer")

                    r.state == "draft" ->
                      t(@lang, "Last version", "Vorige weergawe")

                    true ->
                      t(@lang, "View", "Bekyk")
                  end}</a>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
        <nav :if={@result.pages > 1} aria-label="Pagination" class="pager row">
          <.link :if={@result.page > 1} patch={filter(assigns, %{"page" => @result.page - 1})}>{t(
            @lang,
            "Previous",
            "Vorige"
          )}</.link>
          <span>{@result.page} / {@result.pages}</span>
          <.link
            :if={@result.page < @result.pages}
            patch={filter(assigns, %{"page" => @result.page + 1})}
          >{t(@lang, "Next", "Volgende")}</.link>
        </nav>
      </div>
    </div>
    """
  end
end
