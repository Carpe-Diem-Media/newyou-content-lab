defmodule LabWeb.VersionLive do
  use LabWeb, :live_view
  alias Lab.{Content, Publishing}
  alias LabWeb.Desk.Data
  @decisions %{"approve" => :approve, "reject" => :reject, "changes" => :request_changes}
  @locales %{"en" => "en", "af" => "af"}

  def mount(%{"id" => id} = params, _, socket) do
    actor = socket.assigns.actor

    with {:ok, _} <- Ecto.UUID.cast(id),
         {:ok, version} <- Content.version(actor, id) do
      scope = Data.review_scope(actor.role)
      lang = if scope in ["en", "af"], do: scope, else: socket.assigns.lang

      if connected?(socket), do: :timer.send_interval(5000, :refresh)

      {:ok,
       socket
       |> assign(
         version: version,
         locale: lang,
         scope: scope,
         origin: LabWeb.Admin.origin(params["from"] || "/queue"),
         narrow: false
       )
       |> refresh()}
    else
      _ -> {:ok, redirect(socket, to: "/library")}
    end
  end

  defp refresh(%{assigns: %{actor: actor, version: v}} = socket) do
    assign(socket,
      previous: match?({:ok, _}, Publishing.active(actor, v.article_id)),
      summary: Publishing.summary(actor, v.id),
      events: Publishing.history(actor, v.article_id)
    )
  end

  def handle_info(:refresh, socket), do: {:noreply, refresh(socket)}

  def handle_event("width", _, socket), do: {:noreply, update(socket, :narrow, &(!&1))}

  def handle_event("locale", %{"locale" => locale}, socket) when is_map_key(@locales, locale),
    do: {:noreply, assign(socket, locale: locale)}

  def handle_event("act", params, %{assigns: %{actor: a, version: v, lang: l}} = socket) do
    note =
      case params["note"] do
        s when is_binary(s) -> String.trim(s)
        _ -> ""
      end

    result =
      case params["command"] do
        op when is_map_key(@decisions, op) ->
          if comparing?(socket.assigns.scope, socket.assigns.locale),
            do: {:error, :return_to_assigned_language},
            else: Publishing.decide(a, v.id, @decisions[op], note)

        "correct" when note != "" ->
          Lab.Publishing.correct(a, v.id, note)

        "publish" ->
          Publishing.publish(a, v.id)

        "withdraw" when note != "" ->
          Publishing.withdraw(a, v.id, note)

        "schedule" ->
          with due when is_binary(due) <- params["due"],
               {:ok, naive} <- NaiveDateTime.from_iso8601(due <> ":00"),
               dt = DateTime.from_naive!(naive, "Etc/UTC"),
               :gt <- DateTime.compare(dt, DateTime.utc_now()) do
            Publishing.schedule(a, v.id, dt)
          else
            _ -> {:error, :future_time_required}
          end

        "cancel" ->
          Publishing.cancel(a, v.id)

        "retry" ->
          Publishing.retry(a, v.id)

        _ ->
          {:error, :reason_required}
      end

    socket = socket |> clear_flash() |> refresh()

    case result do
      {:ok, _} ->
        {:noreply, put_flash(socket, :info, t(l, "Decision recorded.", "Besluit aangeteken."))}

      {:error, error} ->
        detail =
          if is_atom(error), do: String.replace(Atom.to_string(error), "_", " "), else: "invalid"

        {:noreply,
         put_flash(socket, :error, t(l, "Action declined", "Aksie geweier") <> " (#{detail})")}
    end
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp comparing?(scope, locale), do: scope in ["en", "af"] and scope != locale

  defp scope_name("en", lang), do: t(lang, "English", "Engels")
  defp scope_name("af", _), do: "Afrikaans"
  defp scope_name("risk", lang), do: t(lang, "Risk", "Risiko")

  def render(assigns) do
    ~H"""
    <div class="page-head">
      <div class="stack">
        <a id="origin" class="back" href={@origin}><LabWeb.Admin.icon name="back" />{t(
          @lang,
          "Back to inventory",
          "Terug na lys"
        )}</a>
        <h1>{@version.title}</h1>
        <div class="row">
          <span class="badge" data-state={@summary.state}>{label(@summary.state, @lang)}</span>
          <span>{t(@lang, "Revision", "Weergawe")} {@version.revision}</span>
          <span>{t(@lang, "Risk", "Risiko")} {label(@version.risk, @lang)}</span>
        </div>
      </div>
      <a
        :if={@actor.role == :editor}
        class="btn"
        href={LabWeb.Admin.link("/edit/#{@version.article_id}", @origin)}
      >{t(
        @lang,
        "Edit successor",
        "Wysig opvolger"
      )}</a>
    </div>
    <div class="version-grid">
      <section class="stack">
        <div class="row">
          <h2>{t(@lang, "Exact preview", "Presiese voorskou")}</h2>
          <button
            :for={{code, name} <- [{"en", "English"}, {"af", "Afrikaans"}]}
            class="btn"
            type="button"
            phx-click="locale"
            phx-value-locale={code}
            aria-pressed={to_string(@locale == code)}
          >{name}</button>
          <button id="exact-width" phx-click="width" aria-pressed={to_string(@narrow)}>{if @narrow,
            do: t(@lang, "Wide", "Wyd"),
            else: t(@lang, "Narrow", "Smal")}</button>
        </div>
        <article class={["sheet", @narrow && "is-narrow"]} lang={@locale}>
          <LabWeb.Blocks.render_blocks
            blocks={if @locale == "en", do: @version.en, else: @version.af}
            article_id={@version.article_id}
            locale={@locale}
          />
        </article>
        <details>
          <summary>{t(@lang, "Version references", "Weergaweverwysings")}</summary>
          <p>{t(@lang, "Shared", "Gedeel")} <code>{@version.id}</code></p><p>
            EN <code>{@version.en_id}</code>
          </p><p>
            AF <code>{@version.af_id}</code>
          </p>
        </details>
      </section>
      <aside class="stack">
        <section class="panel stack">
          <h2>{t(@lang, "Review record", "Beoordelingsrekord")}</h2>
          <div
            :for={key <- if(@version.risk == :elevated, do: ~w(en af risk), else: ~w(en af))}
            class="split"
          >
            <span>{%{"en" => "English", "af" => "Afrikaans", "risk" => t(@lang, "Risk", "Risiko")}[
              key
            ]}</span>
            <strong>{if key in @summary.approvals,
              do: t(@lang, "Approved", "Goedgekeur"),
              else: t(@lang, "Pending", "Hangende")}</strong>
          </div>
          <p :if={@summary.due_at}>{t(@lang, "Scheduled", "Geskeduleer")} {stamp(@summary.due_at)}</p>
          <p :if={@summary.reason} class="muted">{@summary.reason}</p>
          <%= if Data.assigned?(@actor, %{version: @version, summary: @summary}) do %>
            <%= if comparing?(@scope, @locale) do %>
              <div id="review-comparison" class="stack" role="status">
                <p>
                  {t(
                    @lang,
                    "Comparison only. Your review is for",
                    "Slegs vir vergelyking. Jy beoordeel"
                  )} <strong>{scope_name(@scope, @lang)}</strong>.
                </p>
                <button type="button" phx-click="locale" phx-value-locale={@scope}>
                  {t(@lang, "Return to", "Terug na")} {scope_name(@scope, @lang)}
                </button>
              </div>
            <% else %>
              <form
                data-scope={@scope}
                class="stack"
                phx-submit="act"
                id="review-decision"
              >
                <h3>{t(@lang, "Decision for", "Besluit oor")} {scope_name(@scope, @lang)}</h3>
                <label for="note">{t(@lang, "Review note", "Beoordelingsnota")}</label>
                <textarea name="note" maxlength="500" id="note" rows="3"></textarea>
                <select name="command" aria-label={t(@lang, "Decision", "Besluit")}>
                  <option value="approve">{t(@lang, "Approve", "Keur goed")}</option>
                  <option value="changes">{t(@lang, "Request changes", "Vra wysigings")}</option>
                  <option value="reject">{t(@lang, "Reject", "Keur af")}</option>
                </select>
                <button type="submit" class="btn primary">{t(
                  @lang,
                  "Record review",
                  "Teken beoordeling aan"
                )}</button>
              </form>
            <% end %>
          <% end %>
          <div :if={@actor.role == :publisher} class="stack">
            <h2>{t(@lang, "Publication", "Publikasie")}</h2>
            <button
              :if={@summary.state == :approved}
              type="button"
              class="btn primary"
              phx-click="act"
              phx-value-command="publish"
              id="publish"
            >{t(@lang, "Publish now", "Publiseer nou")}</button>
            <form
              :if={@summary.state == :approved and @previous}
              phx-submit="act"
              class="stack"
              id="correction"
            >
              <input type="hidden" name="command" value="correct" />
              <label for="correction-note">{t(
                @lang,
                "Correction to the live edition",
                "Regstelling van die huidige uitgawe"
              )}</label>
              <input id="correction-note" name="note" required maxlength="500" />
              <button type="submit" class="btn">{t(
                @lang,
                "Publish correction",
                "Publiseer regstelling"
              )}</button>
            </form>
            <form
              :if={@summary.state in [:approved, :scheduled]}
              phx-submit="act"
              class="stack"
              id="schedule"
            >
              <input type="hidden" name="command" value="schedule" />
              <label for="due">{t(@lang, "Release time (UTC)", "Vrystellingstyd (UTC)")}</label>
              <input type="datetime-local" name="due" id="due" required />
              <button type="submit" class="btn">{if @summary.state == :scheduled,
                do: t(@lang, "Reschedule", "Herskeduleer"),
                else: t(@lang, "Schedule", "Skeduleer")}</button>
            </form>
            <button
              :if={@summary.state == :scheduled}
              type="button"
              class="btn"
              phx-click="act"
              phx-value-command="cancel"
            >{t(@lang, "Cancel schedule", "Kanselleer skedule")}</button>
            <button
              :if={@summary.state == :failed}
              type="button"
              class="btn"
              phx-click="act"
              phx-value-command="retry"
            >{t(@lang, "Retry activation", "Probeer weer")}</button>
            <form :if={@summary.state == :published} phx-submit="act" id="withdraw" class="stack">
              <input type="hidden" name="command" value="withdraw" />
              <label for="reason">{t(@lang, "Withdrawal reason", "Onttrekkingsrede")}</label>
              <input name="note" id="reason" required maxlength="500" />
              <button
                type="submit"
                class="btn danger"
                data-confirm={t(@lang, "Withdraw this release?", "Onttrek dié uitgawe?")}
              >{t(@lang, "Withdraw", "Onttrek")}</button>
            </form>
          </div>
        </section>
        <h2>{t(@lang, "Article history", "Artikelgeskiedenis")}</h2>
        <p :if={@events == []} class="muted">
          {t(@lang, "Awaiting first review.", "Wag vir eerste beoordeling.")}
        </p>
        <div :for={event <- @events} class="entry">
          <a href={LabWeb.Admin.link("/versions/#{event.version_id}", @origin)}>{label(
            event.kind,
            @lang
          )}</a>
          <p>{event.actor_id} / {stamp(event.inserted_at)}</p>
          <p :if={event.reason}>{event.reason}</p>
        </div>
      </aside>
    </div>
    """
  end

  defp stamp(dt), do: Calendar.strftime(dt, "%d %b %Y, %H:%M UTC")

  defp label(key, l) do
    en = key |> to_string() |> String.replace("_", " ") |> String.capitalize()

    t(
      l,
      en,
      Map.get(
        %{
          low: "Laag",
          elevated: "Verhoog",
          approved: "Goedgekeur",
          submitted: "Ingedien",
          withdrawn: "Onttrek",
          published: "Gepubliseer",
          scheduled: "Geskeduleer",
          superseded: "Vervang",
          failed: "Misluk",
          rejected: "Afgekeur",
          changes_requested: "Wysigings versoek",
          stale: "Verouderd"
        },
        key,
        en
      )
    )
  end
end
