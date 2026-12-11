defmodule LabWeb.Blocks do
  use Phoenix.Component

  attr(:blocks, :list, required: true)
  attr(:article_id, :string, required: true)
  attr(:locale, :string, required: true)

  def render_blocks(assigns) do
    ~H"""
    <div class="rendered-blocks" lang={@locale}>
      <%= for block <- @blocks do %>
        <%= case block["type"] do %>
          <% "heading" -> %>
            <h2>{block["text"]}</h2>
          <% "paragraph" -> %>
            <p>{block["text"]}</p>
          <% "list" -> %>
            <ul>
              <li :for={line <- lines(block["text"])}>{line}</li>
            </ul>
          <% "quote" -> %>
            <blockquote>{block["text"]}</blockquote>
          <% "image" -> %>
            <img
              :if={uuid?(block["asset"])}
              src={"/assets/private/#{block["asset"]}?article=#{URI.encode_www_form(@article_id)}"}
              alt={block["text"]}
            />
          <% "callout" -> %>
            <aside class="block-callout">{block["text"]}</aside>
          <% "button" -> %>
            <a :if={safe_url?(block["url"])} class="btn primary" href={block["url"]}>{block["text"]}</a>
          <% "link" -> %>
            <a :if={safe_url?(block["url"])} href={block["url"]}>{block["text"]}</a>
          <% "section" -> %>
            <section class="block-section">
              <p :for={line <- lines(block["text"])}>{line}</p>
            </section>
          <% "columns" -> %>
            <div class="block-columns">
              <p :for={column <- columns(block["text"])}>{column}</p>
            </div>
          <% _ -> %>
        <% end %>
      <% end %>
    </div>
    """
  end

  defp lines(value), do: String.split(value || "", "\n", trim: true)
  defp columns(value), do: String.split(value || "", "|", parts: 2)
  defp uuid?(value), do: is_binary(value) and match?({:ok, _}, Ecto.UUID.cast(value))

  defp safe_url?(value) when is_binary(value) do
    case URI.parse(value) do
      %URI{scheme: "https", host: host, userinfo: nil} when is_binary(host) and host != "" -> true
      _ -> false
    end
  end

  defp safe_url?(_), do: false
end
