defmodule Lab.Content do
  use Ash.Domain, backwards_compatible_interface?: false
  require Ash.Query
  alias Lab.Content.{Article, Blocks, LocaleSnapshot, Version}

  resources do
    resource(Article)
    resource(LocaleSnapshot)
    resource(Version)
  end

  def create(actor, title, risk), do: create(actor, title, risk, :article)

  def create(%{role: :editor, id: id} = actor, title, risk, kind)
      when is_binary(title) and risk in [:low, :elevated] and kind in [:article, :education] do
    if String.trim(title) == "" or String.length(title) > 255 or
         String.contains?(title, ["<", ">"]) do
      {:error, :invalid}
    else
      Article
      |> Ash.Changeset.for_create(
        :start_draft,
        %{kind: kind, title: title, risk: risk, author_id: id},
        actor: writer(actor)
      )
      |> Ash.create(actor: writer(actor))
      |> result()
    end
  end

  def create(_, _, _, _), do: {:error, :unauthorized}

  def list(actor) do
    Article |> Ash.Query.sort(updated_at: :desc) |> Ash.read(actor: actor) |> list_result()
  end

  def get(actor, id), do: fetch(Article, actor, id, false)
  def locked(actor, id), do: fetch(Article, actor, id, true)
  def version(actor, id), do: fetch(Version, actor, id, false)

  def versions(actor, article_id) do
    Version
    |> Ash.Query.filter(article_id == ^article_id)
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.read(actor: actor)
    |> list_result()
  end

  def save(%{role: :editor} = actor, id, expected_revision, locale, blocks)
      when locale in ["en", "af"] do
    if Blocks.valid?(blocks) do
      transaction(fn ->
        with {:ok, article} <- locked(actor, id),
             :ok <- revision(article, expected_revision),
             changes <- %{
               String.to_existing_atom(locale) => blocks,
               String.to_existing_atom(locale <> "_revision") => article.revision + 1,
               String.to_existing_atom(locale <> "_author_id") => actor.id,
               :expected_revision => expected_revision
             },
             {:ok, updated} <-
               article
               |> Ash.Changeset.for_update(:save, changes, actor: writer(actor))
               |> Ash.update(actor: writer(actor))
               |> result() do
          {:ok, updated}
        end
      end)
    else
      {:error, :invalid}
    end
  end

  def save(%{role: :editor}, _, _, _, _), do: {:error, :invalid}
  def save(_, _, _, _, _), do: {:error, :unauthorized}

  def cut(%{role: :editor} = actor, id, expected_revision) do
    transaction(fn ->
      with {:ok, article} <- locked(actor, id),
           :ok <- revision(article, expected_revision),
           true <- Blocks.valid?(article.en) and Blocks.valid?(article.af),
           {:ok, en} <- snapshot(actor, article, "en", article.en),
           {:ok, af} <- snapshot(actor, article, "af", article.af),
           {:ok, version} <- create_version(actor, article, en.id, af.id) do
        {:ok, version}
      else
        false -> {:error, :invalid}
        error -> error
      end
    end)
  end

  def cut(_, _, _), do: {:error, :unauthorized}

  defp snapshot(actor, article, locale, blocks) do
    digest =
      :crypto.hash(:sha256, :erlang.term_to_binary(blocks, [:deterministic]))
      |> Base.encode16(case: :lower)

    query =
      LocaleSnapshot
      |> Ash.Query.filter(article_id == ^article.id and locale == ^locale and digest == ^digest)

    case Ash.read_one(query, actor: actor) do
      {:ok, nil} ->
        LocaleSnapshot
        |> Ash.Changeset.for_create(
          :freeze_locale,
          %{
            article_id: article.id,
            locale: locale,
            digest: digest,
            blocks: blocks,
            source_revision: Map.fetch!(article, String.to_existing_atom(locale <> "_revision")),
            source_author_id: Map.fetch!(article, String.to_existing_atom(locale <> "_author_id"))
          },
          actor: writer(actor)
        )
        |> Ash.create(actor: writer(actor))
        |> result()

      {:ok, snapshot} ->
        {:ok, snapshot}

      _ ->
        {:error, :invalid}
    end
  end

  defp create_version(actor, article, en_id, af_id) do
    attrs =
      Map.take(article, [:id, :kind, :revision, :title, :risk, :author_id, :en, :af])
      |> Map.put(:article_id, article.id)
      |> Map.delete(:id)
      |> Map.merge(%{en_id: en_id, af_id: af_id})

    Version
    |> Ash.Changeset.for_create(:submit_version, attrs, actor: writer(actor))
    |> Ash.create(actor: writer(actor))
    |> result()
  end

  defp fetch(resource, actor, id, lock?) do
    if readable?(actor) do
      query = Ash.Query.filter(resource, id == ^id)
      query = if lock?, do: Ash.Query.lock(query, :for_update), else: query

      case Ash.read_one(query, actor: actor) do
        {:ok, nil} -> {:error, :not_found}
        {:ok, item} -> {:ok, item}
        _ -> {:error, :invalid}
      end
    else
      {:error, :unauthorized}
    end
  end

  defp writer(actor), do: %{actor | role: :content_writer}

  defp readable?(actor),
    do: Lab.Actor.staff?(actor) or (is_map(actor) and actor[:role] == :worker)

  defp revision(%{revision: revision}, revision), do: :ok
  defp revision(_, _), do: {:error, :conflict}
  defp result({:ok, record}), do: {:ok, record}
  defp result(_), do: {:error, :invalid}
  defp list_result({:ok, records}), do: records
  defp list_result(_), do: []

  defp transaction(fun) do
    case Lab.Repo.transaction(fn ->
           case fun.() do
             {:ok, result} -> result
             {:error, error} -> Lab.Repo.rollback(error)
           end
         end) do
      {:ok, record} -> {:ok, record}
      {:error, error} -> {:error, error}
    end
  end
end
