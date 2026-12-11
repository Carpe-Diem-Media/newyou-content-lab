defmodule LabWeb.MediaLive do
  use LabWeb, :live_view

  def mount(_, _, socket) do
    if Lab.Actor.staff?(socket.assigns.actor) do
      {:ok,
       socket
       |> load_library()
       |> assign(:recovering, false)
       |> assign(:fields, %{})
       |> assign(:error, nil)
       |> allow_upload(:image, accept: ~w(.png), max_entries: 1, max_file_size: 5_000_000)}
    else
      {:ok, redirect(socket, to: "/")}
    end
  end

  defp load_library(socket) do
    actor = socket.assigns.actor
    assign(socket, assets: Lab.Media.library(actor), usage: Lab.Media.usage(actor))
  end

  def handle_event("validate", %{"media" => params}, socket),
    do: {:noreply, assign(socket, fields: params, recovering: params["kind"] == "recover")}

  def handle_event("validate", _, socket), do: {:noreply, socket}

  def handle_event("upload", %{"media" => attrs}, socket) do
    results =
      consume_uploaded_entries(socket, :image, fn %{path: path}, _ ->
        case File.read(path) do
          {:ok, bytes} ->
            result =
              case attrs["parent_id"] do
                "" when :erlang.map_get("kind", attrs) == "recover" ->
                  {:error, :source_required}

                id
                when is_binary(id) and id != "" and :erlang.map_get("kind", attrs) == "recover" ->
                  Lab.Media.recover(socket.assigns.actor, id, bytes)

                id
                when is_binary(id) and id != "" and :erlang.map_get("kind", attrs) == "derivative" ->
                  Lab.Media.derivative(socket.assigns.actor, id, bytes, attrs)

                id when is_binary(id) and id != "" ->
                  Lab.Media.version(socket.assigns.actor, id, bytes, attrs)

                _ ->
                  Lab.Media.upload(socket.assigns.actor, bytes, attrs)
              end

            {:ok, result}

          _ ->
            {:ok, {:error, :storage}}
        end
      end)

    case results do
      [{:ok, _}] ->
        {:noreply, socket |> load_library() |> assign(error: nil, fields: %{}, recovering: false)}

      _ ->
        {:noreply, assign(socket, :error, "Upload failed. Check the PNG and all fields.")}
    end
  end

  def handle_event("interrupt", %{"id" => id}, socket) do
    case Lab.Media.interrupt(socket.assigns.actor, id) do
      {:ok, _} -> {:noreply, load_library(socket)}
      _ -> {:noreply, assign(socket, error: "Operation declined")}
    end
  end

  def handle_event("withdraw", %{"id" => id}, socket) do
    case Lab.Media.withdraw(socket.assigns.actor, id) do
      {:ok, _} -> {:noreply, load_library(socket)}
      _ -> {:noreply, assign(socket, :error, "Could not withdraw this image.")}
    end
  end

  def handle_event(_, _, socket), do: {:noreply, socket}

  def render(assigns) do
    ~H"""
    <div class="media-page stack">
      <header class="page-head">
        <h1>{t(@lang, "Media library", "Mediabiblioteek")}</h1><p>
          {t(@lang, "Private PNG images for articles.", "Privaat PNG-beelde vir artikels.")}
        </p>
      </header>
      <p :if={@error} role="alert">{@error}</p>
      <section :if={@actor.role == :editor} class="panel">
        <h2>{t(@lang, "Add an image", "Voeg 'n beeld by")}</h2>
        <form id="media-upload" phx-change="validate" phx-submit="upload" class="stack">
          <label for={@uploads.image.ref}>PNG</label><.live_file_input upload={@uploads.image} />
          <p :for={error <- upload_errors(@uploads.image)} role="alert">{inspect(error)}</p>
          <label>{t(@lang, "Source image", "Bronbeeld")}<select name="media[parent_id]"><option value="">
            {t(@lang, "New master", "Nuwe meester")}
          </option><option
            :for={a <- @assets}
            :if={a.status != :withdrawn}
            value={a.id}
            selected={@fields["parent_id"] == a.id}
          >
            {a.alt_en} / {a.status} / {String.slice(a.id, 0, 6)}
          </option></select></label>
          <label>{t(@lang, "If a source is selected", "Indien ’n bron gekies is")}<select name="media[kind]"><option
            value="version"
            selected={@fields["kind"] == "version"}
          >
            {t(@lang, "New version", "Nuwe weergawe")}
          </option><option value="derivative" selected={@fields["kind"] == "derivative"}>
            {t(@lang, "Derivative", "Afgeleide beeld")}
          </option><option value="recover" selected={@fields["kind"] == "recover"}>
            {t(@lang, "Restore original PNG", "Herstel oorspronklike PNG")}
          </option></select></label>
          <p :if={@recovering}>
            {t(
              @lang,
              "Select a failed source and its exact original file. Metadata stays unchanged.",
              "Kies ’n mislukte bron en die oorspronklike lêer. Metadata bly onveranderd."
            )}
          </p><label>English alt text
          <input
            name="media[alt_en]"
            value={@fields["alt_en"]}
            required={!@recovering}
            maxlength="1000"
          /></label>
          <label>Afrikaanse alt-teks
          <input
            name="media[alt_af]"
            value={@fields["alt_af"]}
            required={!@recovering}
            maxlength="1000"
          /></label>
          <label>{t(@lang, "Rights", "Regte")}
          <input
            name="media[rights]"
            value={@fields["rights"]}
            required={!@recovering}
            maxlength="1000"
          /></label>
          <button class="btn primary" type="submit">{t(@lang, "Upload", "Laai op")}</button>
        </form>
      </section>
      <section>
        <h2>{t(@lang, "Image records", "Beeldrekords")}</h2>
        <p :if={@assets == []} class="empty">{t(@lang, "No images yet.", "Nog geen beelde nie.")}</p>
        <ul class="media-list">
          <li :for={asset <- @assets}>
            <img
              :if={asset.status == :usable}
              src={"/assets/private/#{asset.id}"}
              alt={if @lang == "af", do: asset.alt_af, else: asset.alt_en}
            />
            <div>
              <p>{if @lang == "af", do: asset.alt_af, else: asset.alt_en}</p><p class="muted">
                {asset.rights}
              </p><p>{asset.kind} / {asset.status}</p><code>{asset.id}</code>
              <details>
                <summary>{t(@lang, "Lineage and use", "Herkoms en gebruik")}</summary>
                <p>SHA-256 <code>{asset.checksum}</code></p>
                <p :if={asset.parent_id}>
                  {t(@lang, "Source", "Bron")} <code>{asset.parent_id}</code>
                </p>
                <p :for={v <- Map.get(@usage, asset.id, [])}>
                  <a href={"/versions/#{v.id}"}>{v.title} / {v.revision}</a>
                </p>
              </details>
              <button
                :if={@actor.role == :editor and asset.status == :usable}
                class="btn"
                type="button"
                phx-click="interrupt"
                phx-value-id={asset.id}
                data-confirm={
                  t(
                    @lang,
                    "Simulate lost bytes? Restore with the original PNG.",
                    "Simuleer verlore data? Herstel met die oorspronklike PNG."
                  )
                }
              >{t(@lang, "Simulate storage failure", "Simuleer bergingsfout")}</button>
              <button
                :if={@actor.role == :editor and asset.status != :withdrawn}
                class="btn danger"
                phx-click="withdraw"
                type="button"
                data-confirm={t(@lang, "Withdraw this image?", "Onttrek hierdie beeld?")}
                phx-value-id={asset.id}
              >{t(@lang, "Withdraw", "Onttrek")}</button>
            </div>
          </li>
        </ul>
      </section>
    </div>
    """
  end
end
