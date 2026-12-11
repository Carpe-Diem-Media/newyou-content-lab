defmodule Lab.Media do
  use Ash.Domain, backwards_compatible_interface?: false
  require Ash.Query

  resources do
    resource Lab.Media.Asset
  end

  alias Lab.Media.Asset
  @limit 5_000_000
  @writer %{id: "media", role: :media_writer}
  @png <<137, 80, 78, 71, 13, 10, 26, 10>>

  # Each upload is immutable. A successor points to its immediate source.
  def upload(actor, bytes, attrs), do: create(actor, bytes, attrs, nil, :master)

  def version(actor, parent_id, bytes, attrs),
    do: create(actor, bytes, attrs, parent_id, :version)

  def derivative(actor, parent_id, bytes, attrs),
    do: create(actor, bytes, attrs, parent_id, :derivative)

  defp create(%{role: :editor} = actor, bytes, attrs, parent_id, kind) when is_map(attrs) do
    with true <- valid_png?(bytes),
         {:ok, alt_en} <- required(attrs, :alt_en),
         {:ok, alt_af} <- required(attrs, :alt_af),
         {:ok, rights} <- required(attrs, :rights),
         {:ok, family} <- family(actor, parent_id) do
      id = Ash.UUID.generate()

      params = %{
        id: id,
        family_id: family || id,
        parent_id: parent_id,
        kind: kind,
        bytes: bytes,
        checksum: checksum(bytes),
        alt_en: alt_en,
        alt_af: alt_af,
        rights: rights,
        status: :usable
      }

      case Asset
           |> Ash.Changeset.for_create(:stage, params, actor: @writer)
           |> Ash.create(actor: @writer) do
        {:ok, record} -> {:ok, record}
        _ -> {:error, :storage}
      end
    else
      false -> {:error, :invalid_png}
      {:error, reason} -> {:error, reason}
    end
  end

  defp create(_, _, _, _, _), do: {:error, :forbidden}

  defp required(attrs, key) do
    case Map.get(attrs, key, Map.get(attrs, Atom.to_string(key))) do
      value when is_binary(value) ->
        value = String.trim(value)

        if value != "" and String.length(value) <= 1000,
          do: {:ok, value},
          else: {:error, :invalid_metadata}

      _ ->
        {:error, :invalid_metadata}
    end
  end

  defp family(_, nil), do: {:ok, nil}

  defp family(actor, id) do
    case find(actor, id) do
      {:ok, %{status: :usable, family_id: family}} -> {:ok, family}
      _ -> {:error, :not_found}
    end
  end

  def library(actor) do
    if Lab.Actor.staff?(actor) do
      Asset
      |> Ash.Query.sort(inserted_at: :desc)
      |> Ash.Query.deselect([:bytes])
      |> Ash.read!(actor: actor)
    else
      []
    end
  end

  def usage(actor) do
    for article <- Lab.Content.list(actor),
        version <- Lab.Content.versions(actor, article.id),
        id <- references(version),
        reduce: %{} do
      acc -> Map.update(acc, id, [version], fn old -> [version | old] end)
    end
  end

  def list(actor) do
    if Lab.Actor.staff?(actor) do
      case Asset
           |> Ash.Query.filter(status == :usable)
           |> Ash.Query.deselect([:bytes])
           |> Ash.read(actor: actor) do
        {:ok, assets} -> assets
        _ -> []
      end
    else
      []
    end
  end

  def withdraw(%{role: :editor} = actor, id), do: update_status(actor, id, :withdraw, %{})
  def withdraw(_, _), do: {:error, :forbidden}

  # Local fault injection models a missing private object without altering its digest.
  def interrupt(%{role: :editor} = actor, id), do: update_status(actor, id, :interrupt, %{})
  def interrupt(_, _), do: {:error, :forbidden}

  # Recovery restores only the original bytes, checked against the recorded digest.
  def recover(%{role: :editor} = actor, id, bytes) do
    with {:ok, asset} <- find(actor, id),
         true <-
           asset.status == :failed and valid_png?(bytes) and checksum(bytes) == asset.checksum do
      update_status(actor, id, :recover, %{bytes: bytes})
    else
      false -> {:error, :checksum_mismatch}
      error -> error
    end
  end

  def recover(_, _, _), do: {:error, :forbidden}

  defp update_status(actor, id, action, changes) do
    with {:ok, asset} <- find(actor, id),
         {:ok, result} <-
           asset
           |> Ash.Changeset.for_update(action, changes, actor: @writer)
           |> Ash.update(actor: @writer) do
      {:ok, result}
    else
      _ -> {:error, :not_found}
    end
  end

  defp find(actor, id) do
    case Ash.get(Asset, id, actor: actor) do
      {:ok, nil} -> {:error, :not_found}
      {:ok, asset} -> {:ok, asset}
      _ -> {:error, :not_found}
    end
  end

  def references(version) do
    (Map.get(version, :en, []) ++ Map.get(version, :af, []))
    |> Enum.filter(&(is_map(&1) and &1["type"] == "image"))
    |> Enum.map(& &1["asset"])
    |> Enum.uniq()
  end

  def eligible?(version) do
    worker = Lab.Actor.get("worker")

    Enum.all?(references(version), fn id ->
      case find(worker, id) do
        {:ok, asset} -> usable?(asset)
        _ -> false
      end
    end)
  end

  def bytes(actor, id, article_id) do
    allowed = Lab.Actor.staff?(actor) or participant_reference?(actor, id, article_id)

    if allowed do
      case find(Lab.Actor.get("worker"), id) do
        {:ok, asset} -> if usable?(asset), do: {:ok, asset.bytes}, else: {:error, :not_found}
        _ -> {:error, :not_found}
      end
    else
      {:error, :not_found}
    end
  end

  defp participant_reference?(%{role: :participant} = actor, id, article_id)
       when is_binary(article_id) do
    Enum.any?(["en", "af"], fn locale ->
      case Lab.Publishing.deliver(actor, article_id, locale) do
        {:ok, %{blocks: blocks}} -> id in references(%{en: blocks, af: []})
        _ -> false
      end
    end)
  end

  defp participant_reference?(_, _, _), do: false

  defp usable?(asset),
    do:
      asset.status == :usable and valid_png?(asset.bytes) and
        checksum(asset.bytes) == asset.checksum

  defp checksum(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

  def valid_png?(bytes) when is_binary(bytes) and byte_size(bytes) <= @limit do
    case bytes do
      <<@png, rest::binary>> -> chunks(rest, :header, [])
      _ -> false
    end
  end

  def valid_png?(_), do: false

  defp chunks(<<length::32, type::binary-size(4), rest::binary>>, phase, seen)
       when length <= @limit and byte_size(rest) >= length + 4 do
    <<data::binary-size(^length), crc::32, tail::binary>> = rest

    if :erlang.crc32(type <> data) == crc do
      case {phase, type, data, tail} do
        {:header, "IHDR", <<w::32, h::32, 8, mode, 0, 0, 0>>, _}
        when w > 0 and h > 0 and w <= 4096 and h <= 4096 and mode in [0, 2, 4, 6] and
               w * h <= 4_000_000 ->
          chunks(tail, {w * %{0 => 1, 2 => 3, 4 => 2, 6 => 4}[mode], h}, [])

        {{_, _}, "IDAT", _, _} ->
          chunks(tail, phase, [data | seen])

        {{stride, h}, "IEND", <<>>, <<>>} ->
          pixels?(Enum.reverse(seen), stride, h)

        {{_, _}, "IHDR", _, _} ->
          false

        {{_, _}, <<c, _::binary>>, _, _} when c in ?a..?z ->
          chunks(tail, phase, seen)

        _ ->
          false
      end
    else
      false
    end
  end

  defp chunks(_, _, _), do: false

  defp pixels?(parts, stride, h) do
    z = :zlib.open()

    try do
      :ok = :zlib.inflateInit(z)
      pixels = inflate(z, parts, (stride + 1) * h, [])
      :ok = :zlib.inflateEnd(z)

      byte_size(pixels) == (stride + 1) * h and
        Enum.all?(0..(h - 1), &(:binary.at(pixels, &1 * (stride + 1)) <= 4))
    rescue
      _ -> false
    after
      :zlib.close(z)
    end
  end

  defp inflate(z, data, left, acc) do
    {status, out} = :zlib.safeInflate(z, data)
    remaining = left - IO.iodata_length(out)

    cond do
      remaining < 0 -> raise ArgumentError
      status == :finished -> IO.iodata_to_binary(Enum.reverse([out | acc]))
      true -> inflate(z, [], remaining, [out | acc])
    end
  end
end
