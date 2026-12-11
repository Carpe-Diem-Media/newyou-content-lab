defmodule Lab.Content.Blocks do
  @types ~w(heading paragraph list quote image callout button link section columns)
  @uuid ~r/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

  def valid?(blocks) when is_list(blocks) and length(blocks) in 1..60 do
    Enum.all?(blocks, &valid_block?/1) and
      length(Enum.uniq_by(blocks, & &1["id"])) == length(blocks)
  end

  def valid?(_), do: false

  defp valid_block?(%{"id" => id, "type" => type, "v" => 1, "text" => text} = block)
       when is_binary(id) and is_binary(type) and is_binary(text) do
    extra =
      case type do
        t when t in ["link", "button"] -> ["url"]
        "image" -> ["asset"]
        _ -> []
      end

    type in @types and
      Enum.sort(Map.keys(block)) == Enum.sort(["id", "type", "v", "text"] ++ extra) and
      Regex.match?(@uuid, id) and String.length(text) <= 4000 and String.trim(text) != "" and
      not Regex.match?(~r/<[^>]*>|```|`[^`]+`/u, text) and valid_extra?(type, block) and
      valid_text?(type, text)
  end

  defp valid_block?(_), do: false

  defp valid_extra?(type, %{"url" => url}) when type in ["link", "button"] and is_binary(url) do
    case URI.parse(url) do
      %URI{scheme: "https", host: host, userinfo: nil} when is_binary(host) and host != "" -> true
      _ -> false
    end
  end

  defp valid_extra?("image", %{"asset" => asset}) when is_binary(asset),
    do: Regex.match?(@uuid, asset)

  defp valid_extra?(type, _) when type in ["image", "link", "button"], do: false
  defp valid_extra?(_, _), do: true

  defp valid_text?("columns", text) do
    case String.split(text, "|") do
      [a, b] -> String.trim(a) != "" and String.trim(b) != ""
      _ -> false
    end
  end

  defp valid_text?(type, text) when type not in ["list", "section"],
    do: not String.contains?(text, ["\n", "\r"])

  defp valid_text?(_, _), do: true
end
