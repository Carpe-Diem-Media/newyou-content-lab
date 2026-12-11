defmodule Lab.ReleaseTest do
  use ExUnit.Case, async: false
  alias Lab.{Actor, Content, Publishing, Media}
  alias Lab.Publishing.Entry
  import Phoenix.LiveViewTest
  import Phoenix.ConnTest
  @endpoint LabWeb.Endpoint
  @editor Actor.get("editor")
  @publisher Actor.get("publisher")
  defp blocks(text),
    do: [%{"id" => Ecto.UUID.generate(), "type" => "paragraph", "v" => 1, "text" => text}]

  defp approve(a) do
    {:ok, v} = Content.cut(@editor, a.id, a.revision)

    for role <- ~w(reviewer_en reviewer_af) do
      assert {:ok, _} = Publishing.decide(Actor.get(role), v.id, :approve, "OK")
    end

    v
  end

  test "editor and publisher cannot invoke internal writes directly" do
    {:ok, a} = Content.create(@editor, "A", :low)
    {:ok, _} = Content.save(@editor, a.id, 0, "en", blocks("One"))
    {:ok, a} = Content.save(@editor, a.id, 1, "af", blocks("Een"))
    v = approve(a)
    entry = Ash.get!(Entry, %{version_id: v.id}, actor: @publisher)
    cs = Ash.Changeset.for_update(entry, :activate, %{target: :published}, actor: @publisher)
    assert {:error, %Ash.Error.Forbidden{}} = Ash.update(cs)

    attrs =
      Map.take(v, [:article_id, :title, :kind, :risk, :author_id, :en, :af, :en_id, :af_id])
      |> Map.put(:revision, 77)

    cs = Ash.Changeset.for_create(Content.Version, :submit_version, attrs, actor: @editor)
    assert {:error, %Ash.Error.Forbidden{}} = Ash.create(cs)
    assert {:error, _} = Publishing.deliver(Actor.get("participant"), a.id, "en")
  end

  test "correction is a reviewed successor with its own evidence and preserved original" do
    {:ok, a} = Content.create(@editor, "Guide", :low, :education)
    {:ok, _} = Content.save(@editor, a.id, 0, "en", blocks("One"))
    {:ok, a} = Content.save(@editor, a.id, 1, "af", blocks("Een"))
    v = approve(a)
    assert v.kind == :education
    assert {:ok, _} = Publishing.publish(@publisher, v.id)
    {:ok, a} = Content.save(@editor, a.id, 2, "en", blocks("One corrected"))
    updated = approve(a)
    assert {:ok, _} = Publishing.correct(@publisher, updated.id, "Correct spelling")
    assert %{state: :superseded} = Publishing.summary(@editor, v.id)

    assert [%{kind: :correction, reason: "Correct spelling"} | _] =
             Publishing.history(@editor, a.id)

    assert {:ok, original} = Content.version(@editor, v.id)
    fields = Enum.map(Ash.Resource.Info.attributes(Content.Version), & &1.name)
    assert Map.take(original, fields) == Map.take(v, fields)

    assert {:ok, %{blocks: [%{"text" => "One corrected"}]}} =
             Publishing.deliver(Actor.get("participant"), a.id, "en")
  end

  test "failed correction preserves reason after a storage retry" do
    {:ok, a} = Content.create(@editor, "Correction retry", :low)
    {:ok, _} = Content.save(@editor, a.id, 0, "en", blocks("One"))
    {:ok, a} = Content.save(@editor, a.id, 1, "af", blocks("Een"))
    first = approve(a)
    {:ok, _} = Publishing.publish(@publisher, first.id)
    png = File.read!("priv/repo/sample.png")

    {:ok, asset} =
      Media.upload(@editor, png, %{alt_en: "Weave", alt_af: "Weefsel", rights: "Synthetic"})

    image = Map.merge(hd(blocks("Weave")), %{"type" => "image", "asset" => asset.id})
    {:ok, a} = Content.save(@editor, a.id, 2, "en", [image])
    replacement = approve(a)
    {:ok, _} = Media.interrupt(@editor, asset.id)

    assert {:ok, %{state: :failed}} =
             Publishing.correct(@publisher, replacement.id, "Replace illustration")

    {:ok, _} = Media.recover(@editor, asset.id, png)
    assert {:ok, %{state: :published}} = Publishing.retry(@publisher, replacement.id)

    assert [%{kind: :correction, reason: "Replace illustration"} | _] =
             Publishing.history(@editor, a.id)
  end

  test "stale editor socket retains its local change and cannot overwrite another save" do
    {:ok, a} = Content.create(@editor, "Stale", :low)
    conn = build_conn() |> Plug.Test.init_test_session(%{actor: "editor"})
    {:ok, view, _} = live(conn, "/edit/#{a.id}")
    render_click(view, "add", %{"type" => "paragraph"})
    render_change(view, "change", %{"block" => %{"text" => "Mine"}})
    {:ok, _} = Content.save(@editor, a.id, 0, "en", blocks("Other"))
    html = render_click(view, "save")
    assert html =~ "conflict" and html =~ "Mine"
    assert {:ok, %{en: [%{"text" => "Other"}]}} = Content.get(@editor, a.id)
  end

  test "invalid compressed PNG or excessive size is refused" do
    chunk = fn t, b -> <<byte_size(b)::32, t::binary, b::binary, :erlang.crc32(t <> b)::32>> end

    png =
      <<137, 80, 78, 71, 13, 10, 26, 10>> <>
        chunk.("IHDR", <<1::32, 1::32, 8, 6, 0, 0, 0>>) <>
        chunk.("IDAT", "broken") <> chunk.("IEND", "")

    refute Media.valid_png?(png)
    refute Media.valid_png?(:binary.copy("a", 5_000_001))
  end
end
