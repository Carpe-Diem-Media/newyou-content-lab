defmodule LabWeb.BuilderBlocksTest do
  use ExUnit.Case, async: false
  import Phoenix.LiveViewTest

  test "renders fixed block types as escaped content and rejects unsafe links" do
    blocks = [
      %{"type" => "heading", "text" => "<script>hello</script>"},
      %{"type" => "list", "text" => "One\nTwo"},
      %{"type" => "columns", "text" => "Left|Right"},
      %{"type" => "link", "text" => "Unsafe", "url" => "javascript:alert(1)"},
      %{"type" => "button", "text" => "Visit", "url" => "https://example.com"}
    ]

    html =
      render_component(&LabWeb.Blocks.render_blocks/1,
        blocks: blocks,
        article_id: "article",
        locale: "en"
      )

    assert html =~ "&lt;script&gt;hello&lt;/script&gt;"
    assert html =~ "<li>One</li>"
    assert html =~ "Left"
    assert html =~ "https://example.com"
    refute html =~ "javascript:"
    refute html =~ "<script>"
  end

  test "image uses the private asset endpoint and supplied alternative text" do
    id = Ecto.UUID.generate()

    html =
      render_component(&LabWeb.Blocks.render_blocks/1,
        blocks: [%{"type" => "image", "text" => "A tree", "asset" => id}],
        article_id: "article",
        locale: "af"
      )

    assert html =~ "/assets/private/#{id}?article=article"
    assert html =~ ~s(alt="A tree")
    assert html =~ ~s(lang="af")
  end
end
