defmodule LabWeb.MediaLive do
  use LabWeb, :live_view

  def mount(_, _, socket) do
    if Lab.Actor.staff?(socket.assigns.actor) do
      {:ok,
       socket
       |> assign(:assets, Lab.Media.list(socket.assigns.actor))
       |> assign(:error, nil)
       |> allow_upload(:image, accept: ~w(.png), max_entries: 1, max_file_size: 5_000_000)}
    else
      {:ok, redirect(socket, to: "/")}
    end
  end

  def handle_event("validate", _, socket), do: {:noreply, socket}

  def handle_event("upload", %{"media" => attrs}, socket) do
    results =
      consume_uploaded_entries(socket, :image, fn %{path: path}, _ ->
        case File.read(path) do
          {:ok, bytes} ->
            result =
              case attrs["parent_id"] do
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
        {:noreply,
         socket |> assign(:assets, Lab.Media.list(socket.assigns.actor)) |> assign(:error, nil)}

      _ ->
        {:noreply, assign(socket, :error, "Upload failed. Check the PNG and all fields.")}
    end
  end

  def handle_event("withdraw", %{"id" => id}, socket) do
    case Lab.Media.withdraw(socket.assigns.actor, id) do
      {:ok, _} -> {:noreply, assign(socket, :assets, Lab.Media.list(socket.assigns.actor))}
      _ -> {:noreply, assign(socket, :error, "Could not withdraw this image.")}
    end
  end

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
        <form phx-change="validate" phx-submit="upload" class="stack">
          <label for="media-file">PNG</label><.live_file_input
            upload={@uploads.image}
            id="media-file"
          />
          <p :for={error <- upload_errors(@uploads.image)} role="alert">{inspect(error)}</p>
          <label>Source image ID (optional, for a new version) <input name="media[parent_id]" /></label>
          <label>English alt text <input name="media[alt_en]" required maxlength="1000" /></label>
          <label>Afrikaanse alt-teks <input name="media[alt_af]" required maxlength="1000" /></label>
          <label>{t(@lang, "Rights", "Regte")}
          <input name="media[rights]" required maxlength="1000" /></label>
          <button class="btn primary" type="submit">{t(@lang, "Upload", "Laai op")}</button>
        </form>
      </section>
      <section>
        <h2>{t(@lang, "Available images", "Beskikbare beelde")}</h2>
        <p :if={@assets == []} class="empty">{t(@lang, "No images yet.", "Nog geen beelde nie.")}</p>
        <ul class="media-list">
          <li :for={asset <- @assets}>
            <img
              src={"/assets/private/#{asset.id}"}
              alt={if @lang == "af", do: asset.alt_af, else: asset.alt_en}
            />
            <div>
              <p>{if @lang == "af", do: asset.alt_af, else: asset.alt_en}</p><p class="muted">
                {asset.rights}
              </p><code>{asset.id}</code>
              <button
                :if={@actor.role == :editor}
                class="btn danger"
                phx-click="withdraw"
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
