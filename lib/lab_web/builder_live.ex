defmodule LabWeb.BuilderLive do
  use LabWeb, :live_view

  @types ~w(heading paragraph list quote image callout button link section columns)

  def mount(%{"id" => id}, _session, socket) do
    case Lab.Content.get(socket.assigns.actor, id) do
      {:ok, article} ->
        locale = socket.assigns.lang

        {:ok,
         assign(socket,
           article: article,
           images: Lab.Media.list(socket.assigns.actor),
           locale: locale,
           drafts: %{"en" => article.en, "af" => article.af},
           selected: nil,
           dirty: MapSet.new(),
           message: nil,
           preview: "wide"
         )}

      {:error, _} ->
        {:ok, socket |> put_flash(:error, "Article unavailable") |> redirect(to: "/library")}
    end
  end

  def handle_event("locale", %{"locale" => locale}, socket) when locale in ["en", "af"] do
    {:noreply, assign(socket, locale: locale, selected: nil, message: nil)}
  end

  def handle_event("preview", %{"size" => size}, socket) when size in ["wide", "narrow"],
    do: {:noreply, assign(socket, preview: size)}

  def handle_event("select", %{"id" => id}, socket), do: {:noreply, assign(socket, selected: id)}

  def handle_event("add", %{"type" => type}, socket) when type in @types do
    edit(socket, fn blocks ->
      block = %{"id" => Ecto.UUID.generate(), "type" => type, "v" => 1, "text" => ""}
      block = if type in ["link", "button"], do: Map.put(block, "url", ""), else: block
      block = if type == "image", do: Map.put(block, "asset", ""), else: block
      {blocks ++ [block], block["id"]}
    end)
  end

  def handle_event("change", %{"block" => params}, socket) when is_map(params) do
    edit(socket, fn blocks ->
      updated =
        Enum.map(blocks, fn block ->
          if block["id"] == socket.assigns.selected do
            Enum.reduce(["text", "url", "asset"], block, fn key, acc ->
              if Map.has_key?(acc, key) and is_binary(params[key]),
                do: Map.put(acc, key, params[key]),
                else: acc
            end)
          else
            block
          end
        end)

      {updated, socket.assigns.selected}
    end)
  end

  def handle_event("remove", %{"id" => id}, socket),
    do: edit(socket, fn blocks -> {Enum.reject(blocks, &(&1["id"] == id)), nil} end)

  def handle_event("duplicate", %{"id" => id}, socket) do
    edit(socket, fn blocks ->
      case Enum.find_index(blocks, &(&1["id"] == id)) do
        nil ->
          {blocks, socket.assigns.selected}

        index ->
          copy = blocks |> Enum.at(index) |> Map.put("id", Ecto.UUID.generate())
          {List.insert_at(blocks, index + 1, copy), copy["id"]}
      end
    end)
  end

  def handle_event("move", %{"id" => id, "direction" => direction}, socket)
      when direction in ["up", "down"] do
    edit(socket, fn blocks ->
      index = Enum.find_index(blocks, &(&1["id"] == id))
      destination = if index, do: index + if(direction == "up", do: -1, else: 1), else: -1
      {move(blocks, id, destination), id}
    end)
  end

  def handle_event("drop", %{"id" => id, "anchor" => anchor, "before" => before}, socket)
      when is_boolean(before) do
    edit(socket, fn blocks ->
      index = Enum.find_index(blocks, &(&1["id"] == anchor))
      source = Enum.find_index(blocks, &(&1["id"] == id))

      destination =
        if index && source,
          do: index + if(before, do: 0, else: 1) - if(source < index, do: 1, else: 0),
          else: -1

      {move(blocks, id, destination), id}
    end)
  end

  def handle_event("save", _, socket) do
    if editor?(socket) do
      case Lab.Content.save(
             socket.assigns.actor,
             socket.assigns.article.id,
             socket.assigns.article.revision,
             socket.assigns.locale,
             current(socket)
           ) do
        {:ok, article} ->
          {:noreply,
           assign(socket,
             article: article,
             dirty: MapSet.delete(socket.assigns.dirty, socket.assigns.locale),
             message: "Saved"
           )}

        {:error, reason} ->
          {:noreply, assign(socket, message: error_message(reason))}
      end
    else
      {:noreply, assign(socket, message: "Only editors can save.")}
    end
  end

  def handle_event("submit", _, socket) do
    cond do
      not editor?(socket) ->
        {:noreply, assign(socket, message: "Only editors can submit.")}

      MapSet.size(socket.assigns.dirty) > 0 ->
        {:noreply, assign(socket, message: "Save both language drafts before submitting.")}

      true ->
        case Lab.Content.cut(
               socket.assigns.actor,
               socket.assigns.article.id,
               socket.assigns.article.revision
             ) do
          {:ok, version} -> {:noreply, push_navigate(socket, to: "/versions/#{version.id}")}
          {:error, reason} -> {:noreply, assign(socket, message: error_message(reason))}
        end
    end
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp editor?(socket), do: socket.assigns.actor.role == :editor
  defp current(socket), do: socket.assigns.drafts[socket.assigns.locale]

  defp edit(socket, fun) do
    if editor?(socket) do
      {blocks, selected} = fun.(current(socket))

      if length(blocks) > 60 do
        {:noreply, assign(socket, message: "Limit of 60 blocks per language.")}
      else
        {:noreply,
         assign(socket,
           drafts: Map.put(socket.assigns.drafts, socket.assigns.locale, blocks),
           selected: selected,
           dirty: MapSet.put(socket.assigns.dirty, socket.assigns.locale),
           message: nil
         )}
      end
    else
      {:noreply, socket}
    end
  end

  defp move(blocks, id, destination) when destination >= 0 and destination < length(blocks) do
    case Enum.find_index(blocks, &(&1["id"] == id)) do
      nil ->
        blocks

      index ->
        {block, rest} = List.pop_at(blocks, index)
        List.insert_at(rest, destination, block)
    end
  end

  defp move(blocks, _, _), do: blocks

  defp error_message(reason),
    do:
      "Could not save or submit (#{reason}). Check the content and reload if the revision has changed."

  def render(assigns) do
    assigns =
      assign(assigns,
        blocks: current_from_assigns(assigns),
        can_edit: assigns.actor.role == :editor
      )

    assigns = assign(assigns, block: Enum.find(assigns.blocks, &(&1["id"] == assigns.selected)))

    ~H"""
    <div class="builder">
      <header class="builder-head">
        <div>
          <a href="/library">{t(@lang, "Library", "Biblioteek")}</a><h1>{@article.title}</h1><p class="muted">
            {t(@lang, "Draft", "Konsep")} / {t(@lang, "Revision", "Hersiening")} {@article.revision}
          </p>
        </div>
        <div class="row">
          <button type="button" class="btn" phx-click="save" disabled={!@can_edit}>{t(
            @lang,
            "Save draft",
            "Stoor konsep"
          )}</button><button
            type="button"
            class="btn primary"
            phx-click="submit"
            disabled={!@can_edit}
          >{t(@lang, "Submit for review", "Dien vir hersiening in")}</button>
        </div>
      </header>
      <p :if={@message} class="builder-notice" role="status">{@message}</p>
      <div class="builder-toolbar">
        <div class="row" aria-label="Language">
          <button
            :for={locale <- ["en", "af"]}
            type="button"
            class={if @locale == locale, do: "is-active"}
            aria-pressed={to_string(@locale == locale)}
            phx-click="locale"
            phx-value-locale={locale}
          >{if locale == "en", do: "English", else: "Afrikaans"}<span :if={
            MapSet.member?(@dirty, locale)
          }> *</span></button>
        </div>
        <div class="row" aria-label="Preview width">
          <button
            :for={{size, label} <- [{"wide", "Wide"}, {"narrow", "Narrow"}]}
            type="button"
            class={if @preview == size, do: "is-active"}
            aria-pressed={to_string(@preview == size)}
            phx-click="preview"
            phx-value-size={size}
          >{label}</button>
        </div>
      </div>
      <div class="builder-workspace">
        <aside class="builder-palette" aria-label="Block palette">
          <h2>{t(@lang, "Add a block", "Voeg 'n blok by")}</h2><p class="muted">
            {t(
              @lang,
              "Choose a block to add it to the page.",
              "Kies 'n blok om dit by die bladsy te voeg."
            )}
          </p><button
            :for={type <- ~w(heading paragraph list quote image callout button link section columns)}
            type="button"
            phx-click="add"
            phx-value-type={type}
            disabled={!@can_edit}
          ><span>+</span> {String.capitalize(type)}</button>
        </aside>
        <section class="builder-stage" aria-label="Page canvas">
          <div class="builder-stage-title">
            <h2>{t(@lang, "Page", "Bladsy")}</h2><span class="muted">{length(@blocks)} / 60</span>
          </div><div
            id="builder-canvas"
            phx-hook="Builder"
            data-editable={to_string(@can_edit)}
            class={["builder-canvas", @preview == "narrow" && "is-narrow"]}
          >
            <p :if={@blocks == []} class="empty">
              {t(@lang, "Add a block to start your page.", "Voeg 'n blok by om jou bladsy te begin.")}
            </p>
            <article
              :for={{block, index} <- Enum.with_index(@blocks)}
              data-node-id={block["id"]}
              draggable={to_string(@can_edit)}
              class={["builder-block", @selected == block["id"] && "is-selected"]}
            >
              <div class="builder-block-bar">
                <button
                  type="button"
                  class="builder-select"
                  phx-click="select"
                  phx-value-id={block["id"]}
                  aria-label={"Edit #{block["type"]} block #{index + 1}"}
                ><span aria-hidden="true">⠿</span> {String.capitalize(block["type"])}</button><div class="row builder-actions">
                  <button
                    type="button"
                    phx-click="move"
                    phx-value-id={block["id"]}
                    phx-value-direction="up"
                    disabled={!@can_edit || index == 0}
                    aria-label="Move up"
                  >↑</button><button
                    type="button"
                    phx-click="move"
                    phx-value-id={block["id"]}
                    phx-value-direction="down"
                    disabled={!@can_edit || index == length(@blocks) - 1}
                    aria-label="Move down"
                  >↓</button><button
                    type="button"
                    phx-click="duplicate"
                    phx-value-id={block["id"]}
                    disabled={!@can_edit}
                    aria-label="Duplicate block"
                  >⧉</button><button
                    type="button"
                    phx-click="remove"
                    phx-value-id={block["id"]}
                    disabled={!@can_edit}
                    aria-label="Remove block"
                  >×</button>
                </div>
              </div>
              <div class="builder-block-content">
                <LabWeb.Blocks.render_blocks
                  blocks={[block]}
                  article_id={@article.id}
                  locale={@locale}
                /><p :if={block["text"] == ""} class="muted">
                  {t(@lang, "Select to edit", "Kies om te wysig")}
                </p>
              </div>
            </article>
          </div>
        </section>
        <aside class="builder-inspector" aria-label="Block inspector">
          <h2>{t(@lang, "Inspector", "Inspekteur")}</h2>
          <%= if @block do %>
            <p class="muted">{String.capitalize(@block["type"])}</p><form
              phx-change="change"
              id={"inspector-#{@block["id"]}"}
            >
              <label for="block-text">{if @block["type"] == "image",
                do: "Alternative text",
                else: "Text"}</label><textarea
                id="block-text"
                name="block[text]"
                rows="7"
                maxlength="4000"
                disabled={!@can_edit}
              >{@block["text"]}</textarea>
              <p :if={@block["type"] == "list"} class="muted">One item per line.</p><p
                :if={@block["type"] == "columns"}
                class="muted"
              >
                Separate the two columns with |.
              </p><p :if={@block["type"] == "section"} class="muted">
                Separate paragraphs with a new line.
              </p>
              <%= if @block["type"] in ["button", "link"] do %>
                <label for="block-url">HTTPS URL</label><input
                  id="block-url"
                  name="block[url]"
                  type="url"
                  value={@block["url"]}
                  disabled={!@can_edit}
                />
              <% end %>
              <%= if @block["type"] == "image" do %>
                <label for="block-asset">{t(@lang, "Private image", "Privaat beeld")}</label>
                <select id="block-asset" name="block[asset]" disabled={!@can_edit}>
                  <option value="">{t(@lang, "Select an image", "Kies ’n beeld")}</option>
                  <option :for={img <- @images} value={img.id} selected={@block["asset"] == img.id}>
                    {if @locale == "af", do: img.alt_af, else: img.alt_en}
                  </option>
                </select><a href="/media">{t(@lang, "Open media library", "Maak mediabiblioteek oop")}</a>
              <% end %>
            </form>
          <% else %>
            <p class="muted">
              {t(@lang, "Select a block to edit its content.", "Kies 'n blok om die inhoud te wysig.")}
            </p>
          <% end %>
        </aside>
      </div>
    </div>
    """
  end

  defp current_from_assigns(assigns), do: assigns.drafts[assigns.locale]
end
