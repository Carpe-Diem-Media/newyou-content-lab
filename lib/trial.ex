defmodule Trial.Domain do
  use Ash.Domain, validate_config_inclusion?: false

  resources do
    resource(Trial.Queue)
    resource(Trial.Article)
  end
end

defmodule Trial.Queue do
  use Ash.Resource, domain: Trial.Domain, authorizers: [Ash.Policy.Authorizer]

  attributes do
    attribute(:id, :integer, primary_key?: true, allow_nil?: false, public?: true)
    attribute(:status, :atom, public?: true)
  end

  actions do
    read(:work, primary?: true)
  end

  policies do
    policy action(:work) do
      authorize_if(actor_attribute_equals(:role, :editor))
    end
  end
end

defmodule Trial.Article do
  use Ash.Resource, domain: Trial.Domain, authorizers: [Ash.Policy.Authorizer]

  actions do
    action :command, :term do
      argument(:intent, :term, allow_nil?: false)
      run(fn input, ctx -> {:ok, Trial.Store.execute(ctx.actor, input.arguments.intent)} end)
    end
  end

  policies do
    policy action(:command) do
      authorize_if(actor_present())
    end
  end
end

defmodule Trial.Store do
  # One article per disposable DETS database. Each record is a complete,
  # append-only checkpoint. No process state participates in reconstruction.
  def execute(actor, intent) do
    {n, s} = latest()

    case decide(s, actor, intent) do
      {:commit, next} ->
        record = {n + 1, actor.id, DateTime.utc_now(), intent, next}

        if :dets.insert_new(:trial, record) do
          :ok = :dets.sync(:trial)
        else
          :stale
        end

      result ->
        result
    end
  end

  defp latest do
    :dets.foldl(
      fn {i, _, _, _, s}, {n, _} = acc -> if i > n, do: {i, s}, else: acc end,
      {0, nil},
      :trial
    )
  end

  defp decide(nil, %{role: :editor, id: id}, :create) do
    {:commit,
     %{
       item: "sample-1",
       type: :article,
       risk: :editorial_low_risk,
       author: id,
       rev: 0,
       blocks: [],
       texts: %{},
       versions: %{},
       approvals: %{},
       live: nil,
       withdrawn: []
     }}
  end

  defp decide(nil, _, _), do: :forbidden
  defp decide(s, %{role: :auditor}, :history), do: s

  defp decide(s, %{role: :editor}, :rows) do
    for {id, _} <- s.versions do
      status =
        cond do
          id in s.withdrawn -> :withdrawn
          s.live == id -> :live
          true -> :review
        end

      %Trial.Queue{id: id, status: status}
    end
  end

  defp decide(_, _, :rows), do: []

  defp decide(s, %{role: :editor}, {:save, r, blocks}) do
    cond do
      r != s.rev -> :stale
      not valid?(blocks) -> :invalid
      true -> {:commit, %{s | rev: r + 1, blocks: blocks, texts: %{}}}
    end
  end

  defp decide(s, %{role: :editor}, {:move, r, move}) do
    keys = Enum.map(s.blocks, &elem(&1, 0))

    with true <- r == s.rev || :stale,
         %{"parent_id" => "root", "anchor_id" => anchor, "anchor_before" => before, "id" => key}
         when is_boolean(before) <- move,
         true <- key != anchor and key in keys and anchor in keys do
      {item, rest} = List.keytake(s.blocks, key, 0)
      index = Enum.find_index(rest, &(elem(&1, 0) == anchor))

      {:commit,
       %{
         s
         | rev: r + 1,
           blocks: List.insert_at(rest, if(before, do: index, else: index + 1), item)
       }}
    else
      :stale -> :stale
      _ -> :invalid
    end
  end

  defp decide(s, %{role: :editor}, {:translate, r, l, t}) when l in [:en, :af] and is_map(t) do
    cond do
      r != s.rev ->
        :stale

      s.blocks == [] or map_size(t) != length(s.blocks) ->
        :invalid

      Enum.all?(s.blocks, fn {k, _, _} -> is_binary(t[k]) and String.trim(t[k]) != "" end) ->
        {:commit, %{s | rev: r + 1, texts: Map.put(s.texts, l, t)}}

      true ->
        :invalid
    end
  end

  defp decide(s, %{role: :editor}, {:preview, r, l}) do
    if s.rev == r, do: render(s.blocks, s.texts[l]), else: :stale
  end

  defp decide(s, %{role: :editor}, {:cut, r}) do
    cond do
      s.rev != r ->
        :stale

      map_size(s.texts) != 2 ->
        :missing_locale

      Map.has_key?(s.versions, r) ->
        :immutable

      true ->
        locales = Map.new(s.texts, fn {l, t} -> {l, %{id: {r, l}, text: t}} end)
        v = %{shared: r, blocks: s.blocks, locales: locales, author: s.author}

        {:commit,
         %{s | versions: Map.put(s.versions, r, v), approvals: Map.put(s.approvals, r, %{})}}
    end
  end

  defp decide(s, %{role: :editor}, {:review_preview, r, l})
       when is_map_key(s.versions, r) and l in [:en, :af] do
    v = s.versions[r]
    render(v.blocks, v.locales[l].text)
  end

  defp decide(s, a, {:approve, r, scope}) do
    cond do
      s.rev != r or s.versions[r] == nil or r in s.withdrawn ->
        :stale

      scope not in a.scopes ->
        :forbidden

      s.author == a.id ->
        :self_approval

      Map.has_key?(s.approvals[r], scope) ->
        :immutable

      true ->
        subject = if scope == :content, do: r, else: s.versions[r].locales[scope].id

        {:commit,
         put_in(s, [:approvals, r, scope], %{by: a.id, subject: subject, basis: :low_risk_v1})}
    end
  end

  defp decide(s, %{role: :publisher}, {:publish, r}) do
    cond do
      s.rev != r or s.versions[r] == nil or r in s.withdrawn -> :stale
      not Enum.all?([:content, :en, :af], &Map.has_key?(s.approvals[r], &1)) -> :missing_approval
      s.live == r -> :ok
      true -> {:commit, %{s | live: r}}
    end
  end

  defp decide(s, %{role: :publisher}, {:withdraw, r}) when r != nil and s.live == r do
    {:commit, %{s | live: nil, withdrawn: [r | s.withdrawn]}}
  end

  defp decide(s, %{role: :entitled}, {:read, l}) when l in [:en, :af] and s.live != nil do
    v = s.versions[s.live]
    render(v.blocks, v.locales[l].text)
  end

  defp decide(_, _, {:read, _}), do: :unavailable
  defp decide(_, _, _), do: :forbidden

  defp valid?(blocks) when is_list(blocks) and blocks != [] do
    Enum.all?(blocks, fn
      {key, type, 1} when is_binary(key) and key != "" and type in [:heading, :paragraph] -> true
      _ -> false
    end) and Enum.uniq_by(blocks, &elem(&1, 0)) == blocks
  end

  defp valid?(_), do: false
  defp render(_, nil), do: :unavailable

  defp render(blocks, texts) do
    Enum.map_join(blocks, fn {key, type, 1} ->
      tag = %{heading: "h2", paragraph: "p"}[type]
      text = Phoenix.HTML.html_escape(texts[key]) |> Phoenix.HTML.safe_to_string()
      "<#{tag}>#{text}</#{tag}>"
    end)
  end
end

defmodule Trial do
  @actors %{
    writer: {:editor, [:content]},
    reviewer: {:reviewer, [:content]},
    english: {:reviewer, [:en]},
    afrikaans: {:reviewer, [:af]},
    publisher: {:publisher, []},
    guest: {:guest, []},
    buyer: {:entitled, []},
    auditor: {:auditor, []}
  }
  defp actor(id) do
    {role, scopes} = Map.fetch!(@actors, id)
    %{id: id, role: role, scopes: scopes}
  end

  def open(path) do
    {:ok, :trial} = :dets.open_file(:trial, file: String.to_charlist(path), type: :set)
  end

  def close, do: :dets.close(:trial)

  def call(id, intent) do
    Trial.Article
    |> Ash.ActionInput.for_action(:command, %{intent: intent}, actor: actor(id))
    |> Ash.run_action!()
  end

  def queue(id) do
    state = %{
      current_page_size: nil,
      static: %{page_size: nil, config: %{}},
      current_user: actor(id)
    }

    query = Ash.DataLayer.Simple.set_data(Trial.Queue, call(id, :rows))

    MishkaGervaz.Table.Web.DataLoader.PaginationHandler.Default.load_page(
      state,
      query,
      1,
      :work,
      nil
    )
  end

  def drop do
    {json, 0} = System.cmd("node", ["drop.mjs"])
    JSON.decode!(json)
  end

  def blocks, do: [{"body", :paragraph, 1}, {"title", :heading, 1}]
  def words(l), do: %{"title" => %{en: "Sample", af: "Voorbeeld"}[l], "body" => "A < B"}

  def draft do
    :ok = call(:writer, :create)
    :ok = call(:writer, {:save, 0, blocks()})
    :ok = call(:writer, {:move, 1, drop()})
    :ok = call(:writer, {:translate, 2, :en, words(:en)})
  end

  def review do
    draft()
    :ok = call(:writer, {:translate, 3, :af, words(:af)})
    :ok = call(:writer, {:cut, 4})
  end

  def approve(r) do
    :ok = call(:reviewer, {:approve, r, :content})
    :ok = call(:english, {:approve, r, :en})
    :ok = call(:afrikaans, {:approve, r, :af})
  end

  def publish do
    review()
    approve(4)
    :ok = call(:publisher, {:publish, 4})
  end

  def successor do
    :ok = call(:writer, {:translate, 4, :en, Map.put(words(:en), "title", "Next")})
    :ok = call(:writer, {:translate, 5, :af, Map.put(words(:af), "title", "Volgende")})
    :ok = call(:writer, {:cut, 6})
  end
end
