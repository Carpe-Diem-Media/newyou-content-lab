defmodule Lab.ContentTest do
  use ExUnit.Case, async: false
  alias Lab.Content
  defp actor(role), do: Lab.Actor.get(role)

  defp blocks(text),
    do: [%{"id" => Ash.UUID.generate(), "type" => "paragraph", "v" => 1, "text" => text}]

  test "draft revisions, locale reuse, immutable versions and access" do
    editor = actor("editor")
    {:ok, article} = Content.create(editor, "Article", :low)
    assert article.revision == 0
    assert {:error, :invalid} = Content.cut(editor, article.id, 0)
    en = blocks("English")
    af = blocks("Afrikaans")
    {:ok, _} = Content.save(editor, article.id, 0, "en", en)
    assert {:error, :conflict} = Content.save(editor, article.id, 0, "af", af)
    {:ok, _} = Content.save(editor, article.id, 1, "af", af)
    {:ok, first} = Content.cut(editor, article.id, 2)
    {:ok, _} = Content.save(editor, article.id, 2, "af", blocks("Ander"))
    {:ok, second} = Content.cut(editor, article.id, 3)
    assert first.en_id == second.en_id
    refute first.af_id == second.af_id
    assert {:ok, %{af: ^af}} = Content.version(actor("reviewer_en"), first.id)
    assert {:error, :unauthorized} = Content.get(actor("participant"), article.id)
    assert [] == Content.list(actor("participant"))
    assert {:error, :unauthorized} = Content.save(actor("reviewer_en"), article.id, 3, "en", en)
    assert {:ok, _} = Content.get(actor("worker"), article.id)
  end

  test "competing draft writes admit only one revision" do
    editor = actor("editor")
    {:ok, article} = Content.create(editor, "Concurrent", :elevated)

    results =
      1..2
      |> Task.async_stream(fn n -> Content.save(editor, article.id, 0, "en", blocks("#{n}")) end,
        max_concurrency: 2
      )
      |> Enum.map(fn {:ok, result} -> result end)

    assert Enum.count(results, &match?({:ok, _}, &1)) == 1
    assert Enum.count(results, &(&1 == {:error, :conflict})) == 1
  end

  test "block schemas reject extra keys, markup, bad links and duplicates" do
    [block] = blocks("Hello")
    assert Content.Blocks.valid?([block])
    refute Content.Blocks.valid?([block, block])
    refute Content.Blocks.valid?([Map.put(block, "other", true)])
    refute Content.Blocks.valid?([Map.put(block, "text", "<script>bad</script>")])

    refute Content.Blocks.valid?([
             block |> Map.put("type", "link") |> Map.put("url", "http://example.com")
           ])
  end

  test "direct draft action rejects malformed blocks" do
    editor = actor("editor")
    {:ok, article} = Content.create(editor, "Guard", :low)

    changeset =
      Ash.Changeset.for_update(
        article,
        :save,
        %{
          expected_revision: 0,
          en: [%{"text" => "bad"}],
          en_revision: 1,
          en_author_id: editor.id
        },
        actor: editor
      )

    assert {:error, _} = Ash.update(changeset, actor: editor)
  end
end
