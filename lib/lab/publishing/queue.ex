defmodule Lab.Publishing.Queue do
  @moduledoc "Read-only staff projection. Never consulted for a transition."
  use Ash.Resource,
    domain: Lab.Publishing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  require Ash.Query

  postgres do
    table "editorial_queue"
    repo Lab.Repo
    migrate? false
  end

  actions do
    read :desk do
      primary? true
      pagination offset?: true, countable: true, default_limit: 12, max_page_size: 12
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if expr(
                     ^actor(:role) in [:editor, :reviewer_en, :reviewer_af, :approver, :publisher]
                   )
    end
  end

  attributes do
    attribute :id, :uuid, primary_key?: true, allow_nil?: false, public?: true
    attribute :article_id, :uuid, public?: true
    attribute :title, :string, public?: true
    attribute :risk, :atom, public?: true
    attribute :author_id, :string, public?: true
    attribute :revision, :integer, public?: true
    attribute :approvals, {:array, :string}, public?: true
    attribute :state, :atom, public?: true
    attribute :due_at, :utc_datetime_usec, public?: true
    attribute :inserted_at, :utc_datetime_usec, public?: true
  end

  @states ~w(submitted approved scheduled failed rejected changes_requested published superseded withdrawn stale)a
  def query(actor, view, term, filter) do
    term = String.trim(term)

    base =
      if term == "",
        do: Ash.Query.new(__MODULE__),
        else:
          Ash.Query.filter(__MODULE__, fragment("strpos(lower(?),lower(?)) > 0", title, ^term))

    base =
      case Enum.find(@states, &(Atom.to_string(&1) == filter)) do
        nil -> base
        value -> Ash.Query.filter(base, state == ^value)
      end

    case view do
      :queue -> assigned(base, actor)
      :calendar -> base |> Ash.Query.filter(state == :scheduled) |> Ash.Query.sort(due_at: :asc)
      _ -> base
    end
    |> Ash.Query.sort(inserted_at: :desc, id: :asc)
  end

  defp assigned(q, %{role: :publisher}), do: Ash.Query.filter(q, state in [:approved, :failed])

  defp assigned(q, %{role: :editor}),
    do: Ash.Query.filter(q, state in [:changes_requested, :rejected])

  defp assigned(q, actor) do
    scope =
      Map.get(%{reviewer_en: "en", reviewer_af: "af", approver: "risk"}, actor.role, "denied")

    q = if scope == "risk", do: Ash.Query.filter(q, risk == :elevated), else: q

    Ash.Query.filter(
      q,
      state == :submitted and author_id != ^actor.id and ^scope not in approvals
    )
  end

  def page(query, actor, number, size \\ 12) do
    query = Ash.Query.for_read(query, :desk, %{}, actor: actor)

    case Ash.read(query, page: [limit: size, offset: (number - 1) * size, count: true]) do
      {:ok, %{results: [], count: count}} when number > 1 ->
        offset = div(max(0, count - 1), size) * size
        Ash.read(query, page: [limit: size, offset: offset, count: true])

      result ->
        result
    end
  end
end
