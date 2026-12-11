defmodule LabWeb.ReaderLive do
  use LabWeb, :live_view
  alias Lab.Publishing

  def mount(params, _, socket) do
    if connected?(socket), do: :timer.send_interval(3000, :refresh)
    {:ok, socket |> assign(id: params["id"], locale: socket.assigns.lang) |> load()}
  end

  def handle_info(:refresh, socket), do: {:noreply, load(socket)}

  def handle_event("locale", %{"code" => code}, socket) when code in ["en", "af"],
    do: {:noreply, socket |> assign(locale: code) |> load()}

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp load(%{assigns: %{actor: a, id: nil, locale: locale}} = socket),
    do: assign(socket, books: Publishing.library(a, locale), book: nil)

  defp load(%{assigns: %{actor: a, id: id, locale: locale}} = socket) do
    case Ecto.UUID.cast(id) do
      {:ok, uuid} ->
        case Publishing.deliver(a, uuid, locale) do
          {:ok, book} -> assign(socket, book: book, books: [])
          _ -> assign(socket, book: nil, books: [])
        end

      _ ->
        assign(socket, book: nil, books: [])
    end
  end

  def render(assigns) do
    ~H"""
    <div class="reader stack">
      <a :if={@id} href="/reading">{t(@lang, "Reading list", "Leeslys")}</a>
      <h1>{if @book, do: @book.title, else: t(@lang, "Reading list", "Leeslys")}</h1>
      <div :if={@book} class="row">
        <button
          :for={{code, name} <- [{"en", "English"}, {"af", "Afrikaans"}]}
          type="button"
          class="btn"
          phx-click="locale"
          phx-value-code={code}
          aria-pressed={@locale == code}
        >{name}</button>
      </div>
      <article :if={@book} class="sheet" lang={@locale}>
        <LabWeb.Blocks.render_blocks blocks={@book.blocks} article_id={@id} locale={@locale} />
      </article>
      <a :for={book <- @books} class="entry" href={"/read/#{book.id}"}>{book.title}</a>
      <p :if={!@book && @books == []} class="empty">
        {t(
          @lang,
          "No content is available for this account.",
          "Geen inhoud is vir hierdie rekening beskikbaar nie."
        )}
      </p>
    </div>
    """
  end
end
