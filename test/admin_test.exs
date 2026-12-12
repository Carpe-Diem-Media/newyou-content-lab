defmodule LabWeb.AdminTest do
  use ExUnit.Case, async: false
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  alias Lab.{Actor, Content}
  @endpoint LabWeb.Endpoint
  defp conn(role), do: build_conn() |> Plug.Test.init_test_session(%{actor: role})

  test "global demonstrations are distinct from working content" do
    {:ok, demo, _} = live(conn("editor"), "/workspace/command")
    assert has_element?(demo, "#global-nav a[aria-current=page]", "Command Centre")
    assert has_element?(demo, "main", "Navigation demo")
    refute has_element?(demo, "#content-tabs")
    {:ok, posts, _} = live(conn("editor"), "/posts")
    assert has_element?(posts, "#global-nav a[aria-current=page]", "Content")
    assert has_element?(posts, "#content-tabs a[aria-current=page]", "Posts")
    assert has_element?(posts, "#collapse")
    assert has_element?(posts, "#menu-trigger[aria-controls=mobile-nav]")
  end

  test "types share the library, filter before paging and preserve the exact inventory on return" do
    actor = Actor.get("editor")
    term = Ecto.UUID.generate()
    {:ok, a} = Content.create(actor, "Post " <> term, :low)
    {:ok, _} = Content.create(actor, "Page " <> term, :low, :education)
    from = "/posts?search=#{term}&state=draft&view=list"
    {:ok, posts, _} = live(conn("editor"), from)
    assert has_element?(posts, "main", a.title)
    refute has_element?(posts, "main", "Page " <> term)
    {:ok, pages, _} = live(conn("editor"), "/pages?search=" <> term)
    assert has_element?(pages, "main", "Page " <> term)
    refute has_element?(pages, "main", a.title)
    {:ok, library, _} = live(conn("editor"), "/library?search=" <> term)
    assert has_element?(library, "main", a.title)
    assert has_element?(library, "main", "Page " <> term)
    path = "/edit/#{a.id}?" <> URI.encode_query(from: from)
    assert has_element?(posts, "a[href='#{path}']")
    {:ok, edit, _} = live(conn("editor"), path)
    assert has_element?(edit, "#origin[href='#{from}']")
    render_click(edit, "section", %{"name" => "translation"})
    assert has_element?(edit, "#translation-source")
    render_click(edit, "add", %{"type" => "heading"})
    assert has_element?(edit, "#save-state", "Unsaved")
    render_click(edit, "section", %{"name" => "versions"})
    assert has_element?(edit, "#versions-panel")
    render_click(edit, "section", %{"name" => "editor"})
    assert has_element?(edit, "#builder-canvas article")
    {:ok, bad, _} = live(conn("editor"), "/edit/#{a.id}?from=%2F%2Fevil.example")
    assert has_element?(bad, "#origin[href='/library']")
  end

  test "new staff routes deny readers and reviewers cannot create through forged events" do
    for path <- ~w(/posts /pages /settings /workspace/people),
        role <- ~w(guest participant revoked) do
      assert {:error, {:redirect, %{to: "/reading"}}} = live(conn(role), path)
    end

    {:ok, v, _} = live(conn("reviewer_en"), "/posts")
    refute has_element?(v, "#new-content")
    title = Ecto.UUID.generate()
    render_click(v, "create", %{"article" => %{"title" => title, "role" => "editor"}})
    refute Enum.any?(Content.list(Actor.get("editor")), &(&1.title == title))
  end

  test "a role switch on an exact version preserves only a local inventory origin" do
    article = Ecto.UUID.generate()
    path = "/versions/" <> article

    for {requested, expected} <- [
          {"/posts?state=approved", "/posts?state=approved"},
          {"//remote.example", "/library"}
        ] do
      response =
        post(conn("editor"), "/session", %{
          "role" => "publisher",
          "lang" => "en",
          "return" => path,
          "from" => requested
        })

      assert redirected_to(response) == LabWeb.Admin.link(path, expected)
    end
  end

  test "literal search words survive filter changes and Pages creates an education draft" do
    actor = Actor.get("editor")
    term = "All topics " <> Ecto.UUID.generate()
    {:ok, pages, _} = live(conn("editor"), "/pages")
    pages |> element("#new-content") |> render_click()
    assert has_element?(pages, "option[value=education][selected]")

    pages
    |> form(".desk-create-form", article: %{title: term, kind: "education", risk: "low"})
    |> render_submit()

    item = Enum.find(Content.list(actor), &(&1.title == term))
    assert item.kind == :education
    assert_redirect(pages, LabWeb.Admin.link("/edit/" <> item.id, "/pages"))
    {:ok, view, _} = live(conn("editor"), "/pages")
    view |> form("form.filters", search: "all") |> render_submit()
    assert_patch(view, "/pages?search=all")
    assert has_element?(view, "tbody", term)
  end

  test "mobile tools preserve bilingual drafts, localized controls and desktop panel preferences" do
    {:ok, article} = Content.create(Actor.get("editor"), Ecto.UUID.generate(), :low)

    {:ok, view, _} =
      live(Plug.Conn.put_session(conn("editor"), :lang, "af"), "/edit/#{article.id}")

    assert has_element?(view, ".global-search input[aria-keyshortcuts='Control+/ Meta+/']")
    assert has_element?(view, ".global-search kbd", "Ctrl + /")
    render_click(view, "toggle", %{"panel" => "palette"})
    render_click(view, "viewport", %{"mobile" => true})
    assert has_element?(view, "dialog#palette:not([open])", "Opskrif")
    assert has_element?(view, "dialog#inspector:not([open])")
    assert has_element?(view, "#builder-canvas")
    render_click(view, "add", %{"type" => "paragraph"})
    assert_push_event(view, "editor-tool", %{id: "inspector"})
    assert has_element?(view, "label[for=block-text]", "Teks")
    render_click(view, "change", %{"block" => %{"text" => "Eerste konsep"}})
    render_click(view, "locale", %{"locale" => "en"})
    render_click(view, "add", %{"type" => "heading"})
    assert has_element?(view, "#save-state", "Wysigings nog nie gestoor nie (AF, EN)")
    render_click(view, "viewport", %{"mobile" => false})
    refute has_element?(view, "#palette")
    assert has_element?(view, "aside#inspector")
    render_click(view, "locale", %{"locale" => "af"})
    assert has_element?(view, "#builder-canvas", "Eerste konsep")
    render_click(view, "submit", %{})
    assert has_element?(view, ".builder-notice", "Stoor albei")
  end
end
