defmodule Lab.Publishing do
  use Ash.Domain, backwards_compatible_interface?: false
  require Ash.Query
  alias Lab.Publishing.{Entry, Event}

  resources do
    resource Entry
    resource Event
    resource Lab.Publishing.Queue
  end

  @staff [:editor, :reviewer_en, :reviewer_af, :approver, :publisher]
  @reviewers %{reviewer_en: "en", reviewer_af: "af", approver: "risk"}
  @writer %{id: "publishing", role: :publication_writer}
  @worker %{id: "worker", role: :worker}

  def summary(%{role: role} = actor, version_id) when role in @staff do
    with {:ok, version} <- Lab.Content.version(actor, version_id) do
      entry = entry(actor, version.id)
      state = effective_state(entry, version, article(actor, version.article_id))

      %{
        state: state,
        approvals: if(entry, do: entry.approvals, else: []),
        due_at: if(entry, do: entry.due_at, else: nil),
        reason: if(entry, do: entry.reason, else: nil)
      }
    end
  end

  def summary(_, _), do: {:error, :forbidden}

  def history(%{role: role} = actor, article_id) when role in @staff do
    Event
    |> Ash.Query.filter(article_id == ^article_id)
    |> Ash.Query.sort(inserted_at: :desc, id: :desc)
    |> Ash.read!(actor: actor)
    |> Enum.map(&Map.take(&1, [:kind, :actor_id, :version_id, :inserted_at, :reason]))
  end

  def history(_, _), do: []

  def decide(%{role: role} = actor, version_id, decision, note)
      when role in [:reviewer_en, :reviewer_af, :approver] and
             decision in [:approve, :reject, :request_changes] do
    change(actor, version_id, fn version, article, entry ->
      scope = Map.fetch!(@reviewers, role)

      cond do
        actor.id == version.author_id ->
          {:error, :self_review}

        scope == "risk" and version.risk != :elevated ->
          {:error, :forbidden}

        effective_state(entry, version, article) not in [:submitted, :approved] ->
          {:error, :invalid_state}

        scope in entry.approvals ->
          {:error, :already_decided}

        true ->
          approvals =
            if decision == :approve, do: entry.approvals ++ [scope], else: entry.approvals

          state =
            case decision do
              :reject -> :rejected
              :request_changes -> :changes_requested
              :approve -> if approved?(version, approvals), do: :approved, else: :submitted
            end

          persist(
            actor,
            entry,
            %{state: state, approvals: approvals, reason: note},
            decision,
            note
          )
      end
    end)
  end

  def decide(_, _, _, _), do: {:error, :forbidden}

  def publish(%{role: :publisher} = actor, version_id),
    do: change(actor, version_id, &activate(actor, &1, &2, &3, [:approved]))

  def publish(_, _), do: {:error, :forbidden}

  def correct(%{role: :publisher} = actor, version_id, reason) when is_binary(reason) do
    change(actor, version_id, fn v, a, e ->
      if String.trim(reason) != "" and active_entry(actor, v.article_id) != nil do
        activate(actor, v, a, e, [:approved], reason)
      else
        {:error, :no_correction_target}
      end
    end)
  end

  def correct(_, _, _), do: {:error, :forbidden}

  def schedule(%{role: :publisher} = actor, version_id, %DateTime{} = due_at) do
    if DateTime.compare(due_at, DateTime.utc_now()) != :gt do
      {:error, :invalid_due_at}
    else
      change(actor, version_id, fn version, article, entry ->
        if effective_state(entry, version, article) in [:approved, :scheduled] do
          persist(
            actor,
            entry,
            %{state: :scheduled, due_at: due_at, reason: nil},
            :scheduled,
            DateTime.to_iso8601(due_at)
          )
        else
          {:error, :invalid_state}
        end
      end)
    end
  end

  def schedule(_, _, _), do: {:error, :forbidden}

  def cancel(%{role: :publisher} = actor, version_id) do
    change(actor, version_id, fn _version, _article, entry ->
      if entry.state == :scheduled,
        do: persist(actor, entry, %{state: :approved, due_at: nil}, :cancelled, nil),
        else: {:error, :invalid_state}
    end)
  end

  def cancel(_, _), do: {:error, :forbidden}

  def withdraw(%{role: :publisher} = actor, version_id, reason) when is_binary(reason) do
    if String.trim(reason) == "",
      do: {:error, :reason_required},
      else:
        change(actor, version_id, fn _, _, entry ->
          if entry.state == :published,
            do:
              persist(
                actor,
                entry,
                %{state: :withdrawn, reason: reason, due_at: nil},
                :withdrawn,
                reason
              ),
            else: {:error, :invalid_state}
        end)
  end

  def withdraw(_, _, _), do: {:error, :forbidden}

  def retry(%{role: :publisher} = actor, version_id),
    do: change(actor, version_id, &activate(actor, &1, &2, &3, [:failed]))

  def retry(_, _), do: {:error, :forbidden}

  def tick do
    now = DateTime.utc_now()

    Entry
    |> Ash.Query.filter(state == :scheduled and due_at <= ^now)
    |> Ash.read!(actor: @worker)
    |> Enum.each(fn entry ->
      change(@worker, entry.version_id, fn version, article, current ->
        if (current.state == :scheduled and current.due_at) &&
             DateTime.compare(current.due_at, DateTime.utc_now()) != :gt do
          activate(@worker, version, article, current, [:scheduled])
        else
          {:error, :invalid_state}
        end
      end)
    end)

    :ok
  end

  def active(%{role: role} = actor, article_id) when role in @staff do
    case active_entry(actor, article_id) do
      nil -> {:error, :not_found}
      entry -> Lab.Content.version(actor, entry.version_id)
    end
  end

  def active(_, _), do: {:error, :forbidden}

  def library(%{role: :participant} = actor, locale) do
    Entry
    |> Ash.Query.filter(state == :published)
    |> Ash.Query.sort(updated_at: :desc)
    |> Ash.read!(actor: @worker)
    |> Enum.flat_map(fn e ->
      case deliver(actor, e.article_id, locale) do
        {:ok, v} -> [%{id: e.article_id, title: v.title}]
        _ -> []
      end
    end)
  end

  def library(_, _), do: []

  def deliver(%{role: :participant}, article_id, locale) when locale in ["en", "af"] do
    with {:ok, uuid} <- Ecto.UUID.cast(article_id),
         %{} = entry <- active_entry(@worker, uuid),
         {:ok, version} <- Lab.Content.version(@worker, entry.version_id),
         true <- Lab.Media.eligible?(version) do
      {:ok,
       %{
         title: version.title,
         blocks: Map.fetch!(version, String.to_existing_atom(locale)),
         version_id: version.id
       }}
    else
      _ -> {:error, :not_found}
    end
  end

  def deliver(_, _, _), do: {:error, :forbidden}

  defp activate(actor, version, article, entry, allowed, correction \\ nil) do
    correction = correction || entry.correction_reason

    cond do
      entry.state not in allowed or not approved?(version, entry.approvals) ->
        {:error, :invalid_state}

      effective_state(entry, version, article) == :stale and actor.role != :worker ->
        {:error, :stale}

      effective_state(entry, version, article) == :stale ->
        persist(
          actor,
          entry,
          %{state: :stale, due_at: nil, reason: "Version is stale"},
          :stale,
          "Version is stale"
        )

      not Lab.Media.eligible?(version) ->
        persist(
          actor,
          entry,
          %{
            state: :failed,
            due_at: nil,
            reason: "Media is not eligible",
            correction_reason: correction
          },
          :failed,
          "Media is not eligible"
        )

      true ->
        case active_entry(actor, version.article_id) do
          nil ->
            :ok

          old ->
            case persist(actor, old, %{state: :superseded}, :superseded, nil) do
              {:ok, _} -> :ok
              {:error, r} -> Lab.Repo.rollback(r)
            end
        end

        persist(
          actor,
          entry,
          %{state: :published, due_at: nil, reason: correction},
          if(correction, do: :correction, else: :published),
          correction
        )
    end
  end

  defp change(actor, version_id, fun) do
    with {:ok, version} <- Lab.Content.version(actor, version_id) do
      case Lab.Repo.transaction(fn ->
             with {:ok, article} <- Lab.Content.locked(actor, version.article_id),
                  {:ok, entry} <- ensure_entry(actor, version),
                  {:ok, result} <- fun.(version, article, entry) do
               result
             else
               {:error, reason} -> Lab.Repo.rollback(reason)
             end
           end) do
        {:ok, result} -> {:ok, result}
        {:error, reason} when is_atom(reason) -> {:error, reason}
        {:error, _} -> {:error, :persistence_failed}
      end
    end
  end

  defp ensure_entry(actor, version) do
    case entry(actor, version.id) do
      nil ->
        Entry
        |> Ash.Changeset.for_create(:open_review, %{
          article_id: version.article_id,
          version_id: version.id
        })
        |> Ash.create(actor: @writer)
        |> normalize()

      entry ->
        {:ok, entry}
    end
  end

  defp persist(actor, entry, attrs, kind, reason) do
    action =
      case kind do
        k when k in [:approve, :reject, :request_changes] -> :review
        :scheduled -> :schedule
        :cancelled -> :cancel
        k when k in [:withdrawn, :superseded] -> :retire
        _ -> :activate
      end

    attrs = Map.put(Map.delete(attrs, :state), :target, attrs.state)

    with {:ok, updated} <-
           entry
           |> Ash.Changeset.for_update(action, attrs, actor: @writer)
           |> Ash.update(actor: @writer)
           |> normalize(),
         {:ok, _} <-
           Event
           |> Ash.Changeset.for_create(:record, %{
             article_id: entry.article_id,
             version_id: entry.version_id,
             actor_id: actor.id,
             kind: kind,
             reason: reason
           })
           |> Ash.create(actor: @writer)
           |> normalize() do
      {:ok, updated}
    end
  end

  defp normalize({:ok, record}), do: {:ok, record}
  defp normalize({:error, _}), do: {:error, :persistence_failed}

  defp entry(actor, version_id),
    do: Entry |> Ash.Query.filter(version_id == ^version_id) |> Ash.read_one!(actor: actor)

  defp active_entry(actor, article_id),
    do:
      Entry
      |> Ash.Query.filter(article_id == ^article_id and state == :published)
      |> Ash.read_one!(actor: actor)

  defp article(actor, id) do
    case Lab.Content.get(actor, id) do
      {:ok, article} -> article
      _ -> nil
    end
  end

  defp effective_state(entry, version, article) do
    state = if entry, do: entry.state, else: :submitted

    if (state in [:submitted, :approved, :scheduled, :failed] and article) &&
         article.revision != version.revision, do: :stale, else: state
  end

  defp approved?(version, approvals),
    do:
      Enum.all?(
        if(version.risk == :elevated, do: ["en", "af", "risk"], else: ["en", "af"]),
        &(&1 in approvals)
      )
end
