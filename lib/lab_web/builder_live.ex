defmodule LabWeb.BuilderLive do
  use LabWeb, :live_view

  alias LabWeb.Admin
  @types ~w(heading paragraph list quote image callout button link section columns)

  def mount(%{"id" => id} = params, _session, socket) do
    case Lab.Content.get(socket.assigns.actor, id) do
      {:ok, article} ->
        locale = socket.assigns.lang

        {:ok,
         assign(socket,
           article: article,
           origin: Admin.origin(params["from"]),
           section: "editor",
           versions: [],
           mobile: false,
           palette: true,
           inspector: true,
           fullscreen: false,
           previewing: false,
           images: Lab.Media.list(socket.assigns.actor),
           locale: locale,
           drafts: %{"en" => article.en, "af" => article.af},
           selected: nil,
           dirty: MapSet.new(),
           message: nil,
           preview: "wide"
         )}

      {:error, _} ->
        {:ok,
         socket
         |> put_flash(
           :error,
           t(socket.assigns.lang, "Article unavailable", "Artikel nie beskikbaar nie")
         )
         |> redirect(to: "/library")}
    end
  end

  def handle_event("section", %{"name" => name}, socket)
      when name in ~w(editor translation versions review publication) do
    a = socket.assigns

    versions =
      if name in ~w(editor translation), do: [], else: Lab.Content.versions(a.actor, a.article.id)

    live = if name == "publication", do: Lab.Publishing.active(a.actor, a.article.id)
    latest = List.first(versions)
    status = if latest, do: Lab.Publishing.summary(a.actor, latest.id)

    {:noreply,
     assign(socket,
       section: name,
       versions: versions,
       latest_status: status,
       live_version: live,
       previewing: false
     )}
  end

  def handle_event("viewport", %{"mobile" => mobile}, socket) when is_boolean(mobile),
    do: {:noreply, assign(socket, mobile: mobile)}

  def handle_event("toggle", %{"panel" => panel}, %{assigns: %{mobile: true}} = socket)
      when panel in ~w(palette inspector),
      do: {:noreply, push_event(socket, "editor-tool", %{id: panel})}

  def handle_event("toggle", %{"panel" => panel}, socket)
      when panel in ~w(palette inspector fullscreen previewing) do
    key = String.to_existing_atom(panel)
    {:noreply, update(socket, key, &(!&1))}
  end

  def handle_event("locale", %{"locale" => locale}, socket) when locale in ["en", "af"] do
    {:noreply, assign(socket, locale: locale, selected: nil, message: nil)}
  end

  def handle_event("preview", %{"size" => size}, socket) when size in ["wide", "narrow"],
    do: {:noreply, assign(socket, preview: size)}

  def handle_event("select", %{"id" => id}, socket),
    do: {:noreply, inspect_block(assign(socket, selected: id))}

  def handle_event("add", %{"type" => type}, socket) when type in @types do
    {:noreply, updated} =
      edit(socket, fn blocks ->
        block = %{"id" => Ecto.UUID.generate(), "type" => type, "v" => 1, "text" => ""}
        block = if type in ["link", "button"], do: Map.put(block, "url", ""), else: block
        block = if type == "image", do: Map.put(block, "asset", ""), else: block
        {blocks ++ [block], block["id"]}
      end)

    if updated.assigns.selected != socket.assigns.selected,
      do: {:noreply, inspect_block(updated)},
      else: {:noreply, updated}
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
          {:noreply, assign(socket, message: error_message(reason, socket.assigns.lang))}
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
        {:noreply,
         assign(socket,
           message:
             t(
               socket.assigns[:lang],
               "Save both language drafts before submitting.",
               "Stoor albei taalkonsepte voor indiening."
             )
         )}

      true ->
        case Lab.Content.cut(
               socket.assigns.actor,
               socket.assigns.article.id,
               socket.assigns.article.revision
             ) do
          {:ok, version} ->
            {:noreply,
             push_navigate(socket,
               to: Admin.link("/versions/#{version.id}", socket.assigns.origin)
             )}

          {:error, reason} ->
            {:noreply, assign(socket, message: error_message(reason, socket.assigns.lang))}
        end
    end
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  defp inspect_block(%{assigns: %{mobile: true}} = socket),
    do: push_event(socket, "editor-tool", %{id: "inspector"})

  defp inspect_block(socket), do: assign(socket, inspector: true)

  defp editor?(socket), do: socket.assigns.actor.role == :editor
  defp current(socket), do: socket.assigns.drafts[socket.assigns.locale]

  defp edit(socket, fun) do
    if editor?(socket) do
      {blocks, selected} = fun.(current(socket))

      if length(blocks) > 60 do
        {:noreply,
         assign(socket,
           message:
             t(
               socket.assigns[:lang],
               "Limit of 60 blocks per language.",
               "Hoogstens 60 blokke per taal."
             )
         )}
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

  defp error_message(_reason, "af"),
    do:
      "Kon nie stoor of indien nie. Kontroleer die inhoud en herlaai as die weergawe verander het."

  defp error_message(reason, _),
    do:
      "Could not save or submit (#{reason}). Check the content and reload if the revision has changed."

  defp tool(assigns) do
    ~H"""
    <%= if @mobile do %>
      <dialog
        id={@id}
        class={@class}
        aria-label={@label}
        phx-mounted={Phoenix.LiveView.JS.ignore_attributes("open")}
      >
        <form method="dialog">
          <button type="submit">{t(@lang, "Close", "Sluit")}</button>
        </form>
        {render_slot(@inner_block)}
      </dialog>
    <% else %>
      <aside id={@id} class={@class} aria-label={@label}>{render_slot(@inner_block)}</aside>
    <% end %>
    """
  end

  defp block_name(type, "af") do
    %{
      "heading" => "Opskrif",
      "paragraph" => "Paragraaf",
      "list" => "Lys",
      "quote" => "Aanhaling",
      "image" => "Beeld",
      "callout" => "Uitligblok",
      "button" => "Knoppie",
      "link" => "Skakel",
      "section" => "Afdeling",
      "columns" => "Kolomme"
    }[type]
  end

  defp block_name(type, _), do: String.capitalize(type)

  def render(assigns) do
    assigns =
      assign(assigns,
        blocks: current_from_assigns(assigns),
        can_edit: assigns.actor.role == :editor
      )

    assigns = assign(assigns, block: Enum.find(assigns.blocks, &(&1["id"] == assigns.selected)))

    ~H"""
    <div
      id="editor-workspace"
      phx-hook="Editor"
      class={["builder", @fullscreen && "focus-editor"]}
      data-dirty={to_string(MapSet.size(@dirty) > 0)}
    >
      <a class="back" href={@origin} id="origin"><Admin.icon name="back" />{t(
        @lang,
        "Back to inventory",
        "Terug na lys"
      )}</a>
      <header class="builder-head">
        <div>
          <h1>{@article.title}</h1>
          <p class="muted">
            {t(@lang, "Draft revision", "Konsepweergawe")} {@article.revision} /
            <span role="status" id="save-state">
              {if MapSet.size(@dirty) > 0,
                do:
                  t(@lang, "Unsaved changes", "Wysigings nog nie gestoor nie") <>
                    " (" <> (Enum.sort(@dirty) |> Enum.join(", ") |> String.upcase()) <> ")",
                else: t(@lang, "Saved", "Gestoor")}
            </span>
          </p>
        </div>
        <div class="row">
          <button
            id="focus-mode"
            title={t(@lang, "Toggle fullscreen", "Wissel volskerm")}
            aria-pressed={to_string(@fullscreen)}
            phx-click="toggle"
            phx-value-panel="fullscreen"
            aria-label={t(@lang, "Toggle fullscreen", "Wissel volskerm")}
          ><Admin.icon name="expand" /></button>
          <button
            type="button"
            class="btn"
            phx-click="save"
            disabled={!@can_edit || @section not in ["editor", "translation"]}
          >{t(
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
      <nav class="editor-tabs" aria-label={t(@lang, "Article workspace", "Artikelwerkruimte")}>
        <button
          :for={
            {key, en, af} <- [
              {"editor", "Editor", "Redigeerder"},
              {"translation", "Translation", "Vertaling"},
              {"versions", "Versions", "Weergawes"},
              {"review", "Review", "Beoordeling"},
              {"publication", "Publication", "Publikasie"}
            ]
          }
          phx-click="section"
          phx-value-name={key}
          aria-current={if @section == key, do: "page"}
        >{t(@lang, en, af)}</button>
      </nav>
      <p :if={@message && @message != "Saved"} class="builder-notice" role="status">{@message}</p>
      <section
        :if={@section in ["versions", "review", "publication"]}
        id="versions-panel"
        class="panel stack"
      >
        <h2>
          {case @section do
            "versions" -> t(@lang, "Submitted versions", "Ingediende weergawes")
            "review" -> t(@lang, "Latest submission", "Jongste indiening")
            "publication" -> t(@lang, "Publication status", "Publikasiestatus")
          end}
        </h2>
        <p :if={@versions == []} class="muted">
          {t(
            @lang,
            "Save both languages and submit a version for review first.",
            "Stoor albei tale en dien eers ’n weergawe vir beoordeling in."
          )}
        </p>
        <%= if @section=="publication" do %>
          <%= case @live_version do %>
            <% {:ok,v} -> %>
              <a href={Admin.link("/versions/#{v.id}", @origin)}>{t(
                @lang,
                "Live revision",
                "Gepubliseerde weergawe"
              )} {v.revision}</a>
            <% _ -> %>
              <p>{t(@lang, "No active publication.", "Geen aktiewe publikasie nie.")}</p>
          <% end %>
        <% end %>
        <div
          :for={v <- if(@section == "versions", do: @versions, else: Enum.take(@versions, 1))}
          class="split"
        >
          <div>
            <strong>{t(@lang, "Revision", "Weergawe")} {v.revision}</strong>
            <p class="muted">{Calendar.strftime(v.inserted_at, "%d %b %Y, %H:%M UTC")}</p>
            <p :if={@section != "versions"}>
              {LabWeb.Desk.Data.status_label(@latest_status.state, @lang)}
            </p>
          </div>
          <a class="btn" href={Admin.link("/versions/#{v.id}", @origin)}>{t(
            @lang,
            "Open exact version",
            "Maak presiese weergawe oop"
          )}</a>
        </div>
      </section>
      <%= if @section in ["editor","translation"] do %>
        <div class="builder-toolbar">
          <button
            phx-click="toggle"
            phx-value-panel="palette"
            aria-controls="palette"
            aria-haspopup={if @mobile, do: "dialog"}
            aria-expanded={unless @mobile, do: to_string(@palette)}
            disabled={@previewing}
          ><Admin.icon name="plus" />{t(@lang, "Blocks", "Blokke")}</button>
          <div class="row" aria-label={t(@lang, "Language", "Taal")}>
            <button
              :for={locale <- ["en", "af"]}
              type="button"
              class={if @locale == locale, do: "is-active"}
              aria-pressed={to_string(@locale == locale)}
              phx-click="locale"
              phx-value-locale={locale}
            >{if locale == "en", do: t(@lang, "English", "Engels"), else: "Afrikaans"}<span :if={
              MapSet.member?(@dirty, locale)
            }> *</span></button>
          </div>
          <div class="row" aria-label={t(@lang, "Preview width", "Voorskoubreedte")}>
            <button
              phx-click="toggle"
              phx-value-panel="previewing"
              aria-pressed={to_string(@previewing)}
            ><Admin.icon name="eye" />{t(@lang, "Preview", "Voorskou")}</button>
            <button
              :for={
                {size, label} <- [
                  {"wide", t(@lang, "Wide", "Wyd")},
                  {"narrow", t(@lang, "Narrow", "Smal")}
                ]
              }
              :if={@previewing}
              type="button"
              class={if @preview == size, do: "is-active"}
              aria-pressed={to_string(@preview == size)}
              phx-click="preview"
              phx-value-size={size}
            >{label}</button>
          </div>
          <button
            phx-click="toggle"
            phx-value-panel="inspector"
            aria-controls="inspector"
            aria-haspopup={if @mobile, do: "dialog"}
            aria-expanded={unless @mobile, do: to_string(@inspector)}
            disabled={@previewing}
          ><Admin.icon name="platform" />{t(@lang, "Inspector", "Inspekteur")}</button>
        </div>
        <section :if={@section == "translation"} id="translation-source" class="panel stack">
          <h2>
            {t(@lang, "Reference", "Verwysing")} / {if @locale == "af",
              do: t(@lang, "English", "Engels"),
              else: "Afrikaans"}
          </h2>
          <% other = if @locale == "af", do: "en", else: "af" %>
          <p :if={@drafts[other] == []} class="muted">
            {t(@lang, "No text in this language yet.", "Nog geen teks in hierdie taal nie.")}
          </p>
          <LabWeb.Blocks.render_blocks
            blocks={@drafts[other]}
            locale={other}
            article_id={@article.id}
          />
        </section>
        <div :if={@previewing} class="preview-stage">
          <article class={["sheet", @preview == "narrow" && "is-narrow"]} lang={@locale}>
            <p :if={@blocks == []} class="muted">{t(@lang, "Empty draft", "Leë konsep")}</p>
            <LabWeb.Blocks.render_blocks blocks={@blocks} article_id={@article.id} locale={@locale} />
          </article>
        </div>
        <div
          :if={!@previewing}
          class={["builder-workspace", !@palette && "no-palette", !@inspector && "no-inspector"]}
        >
          <.tool
            :if={@mobile || @palette}
            mobile={@mobile}
            lang={@lang}
            id="palette"
            class="builder-palette"
            label={t(@lang, "Block palette", "Blokpalet")}
          >
            <h2>{t(@lang, "Add a block", "Voeg 'n blok by")}</h2><p class="muted">
              {t(
                @lang,
                "Choose a block to add it to the page.",
                "Kies 'n blok om dit by die bladsy te voeg."
              )}
            </p><button
              :for={
                type <- ~w(heading paragraph list quote image callout button link section columns)
              }
              type="button"
              phx-click="add"
              phx-value-type={type}
              disabled={!@can_edit}
            ><span aria-hidden="true">{%{
              "heading" => "H",
              "paragraph" => "¶",
              "list" => "☷",
              "quote" => "“",
              "image" => "▧",
              "callout" => "!",
              "button" => "▭",
              "link" => "↗",
              "section" => "§",
              "columns" => "◫"
            }[type]}</span> {block_name(type, @lang)}</button>
          </.tool>
          <section class="builder-stage" aria-label={t(@lang, "Page canvas", "Bladsy-inhoud")}>
            <div class="builder-stage-title">
              <h2>{t(@lang, "Page", "Bladsy")}</h2><span class="muted">{length(@blocks)} / 60</span>
            </div><div
              id="builder-canvas"
              phx-hook="Builder"
              data-editable={to_string(@can_edit)}
              class={["builder-canvas", @preview == "narrow" && "is-narrow"]}
            >
              <p :if={@blocks == []} class="empty">
                {t(
                  @lang,
                  "Add a block to start your page.",
                  "Voeg 'n blok by om jou bladsy te begin."
                )}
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
                    aria-label={
                      t(
                        @lang,
                        "Edit #{block["type"]} block #{index + 1}",
                        "Wysig blok #{index + 1} (#{block_name(block["type"], @lang)})"
                      )
                    }
                  ><span aria-hidden="true">⠿</span> {block_name(block["type"], @lang)}</button><div class="row builder-actions">
                    <button
                      type="button"
                      phx-click="move"
                      phx-value-id={block["id"]}
                      phx-value-direction="up"
                      disabled={!@can_edit || index == 0}
                      aria-label={t(@lang, "Move up", "Skuif op")}
                    >↑</button><button
                      type="button"
                      phx-click="move"
                      phx-value-id={block["id"]}
                      phx-value-direction="down"
                      disabled={!@can_edit || index == length(@blocks) - 1}
                      aria-label={t(@lang, "Move down", "Skuif af")}
                    >↓</button><button
                      type="button"
                      phx-click="duplicate"
                      phx-value-id={block["id"]}
                      disabled={!@can_edit}
                      aria-label={t(@lang, "Duplicate block", "Dupliseer blok")}
                    >⧉</button><button
                      type="button"
                      phx-click="remove"
                      phx-value-id={block["id"]}
                      disabled={!@can_edit}
                      aria-label={t(@lang, "Remove block", "Verwyder blok")}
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
          <.tool
            :if={@mobile || @inspector}
            mobile={@mobile}
            lang={@lang}
            id="inspector"
            class="builder-inspector"
            label={t(@lang, "Block inspector", "Blokeienskappe")}
          >
            <h2>{t(@lang, "Inspector", "Inspekteur")}</h2>
            <%= if @block do %>
              <p class="muted">{block_name(@block["type"], @lang)}</p><form
                phx-change="change"
                id={"inspector-#{@block["id"]}"}
              >
                <label for="block-text">{if @block["type"] == "image",
                  do: t(@lang, "Alternative text", "Alternatiewe teks"),
                  else: t(@lang, "Text", "Teks")}</label><textarea
                  id="block-text"
                  name="block[text]"
                  rows="7"
                  maxlength="4000"
                  disabled={!@can_edit}
                >{@block["text"]}</textarea>
                <p :if={@block["type"] == "list"} class="muted">
                  {t(@lang, "One item per line.", "Een item per reël.")}
                </p><p
                  :if={@block["type"] == "columns"}
                  class="muted"
                >
                  {t(@lang, "Separate the two columns with |.", "Skei die twee kolomme met |.")}
                </p><p :if={@block["type"] == "section"} class="muted">
                  {t(
                    @lang,
                    "Separate paragraphs with a new line.",
                    "Begin elke paragraaf op ’n nuwe reël."
                  )}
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
                  </select><a href="/media">{t(
                    @lang,
                    "Open media library",
                    "Maak mediabiblioteek oop"
                  )}</a>
                <% end %>
              </form>
            <% else %>
              <p class="muted">
                {t(
                  @lang,
                  "Select a block to edit its content.",
                  "Kies 'n blok om die inhoud te wysig."
                )}
              </p>
            <% end %>
          </.tool>
        </div>
      <% end %>
    </div>
    """
  end

  defp current_from_assigns(assigns), do: assigns.drafts[assigns.locale]
end
