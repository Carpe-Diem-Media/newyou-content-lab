defmodule TrialTest do
  use ExUnit.Case, async: false
  import Trial
  @moduletag :tmp_dir
  setup %{tmp_dir: dir} do
    open(Path.join(dir, "article.db"))
    on_exit(fn -> close() end)
    :ok
  end

  test "Builder anchors reorder the typed draft, text stays inert and preview pins the revision" do
    assert :ok = call(:writer, :create)
    assert :ok = call(:writer, {:save, 0, blocks()})
    assert :ok = call(:writer, {:move, 1, drop()})
    assert :ok = call(:writer, {:translate, 2, :en, words(:en)})
    assert "<h2>Sample</h2><p>A &lt; B</p>" = call(:writer, {:preview, 3, :en})
    assert :forbidden = call(:guest, {:preview, 3, :en})
    assert :stale = call(:writer, {:save, 1, blocks()})
    assert :stale = call(:writer, {:preview, 1, :en})
    assert :invalid = call(:writer, {:move, 3, Map.put(drop(), "parent_id", "dynamic")})
  end

  test "unauthorized edit and bad schemas cannot advance the revision" do
    :ok = call(:writer, :create)
    assert :forbidden = call(:guest, {:save, 0, blocks()})

    for invalid <- [[{"x", :heex, 1}], [{"x", :heading, 2}], blocks() ++ blocks()] do
      assert :invalid = call(:writer, {:save, 0, invalid})
    end

    assert :ok = call(:writer, {:save, 0, blocks()})
  end

  test "required AF absent, no implicit translation" do
    draft()
    assert :missing_locale = call(:writer, {:cut, 3})
    assert :unavailable = call(:buyer, {:read, :af})
  end

  test "review is independent, scoped and cannot publish by itself" do
    review()
    assert :self_approval = call(:writer, {:approve, 4, :content})
    assert :forbidden = call(:english, {:approve, 4, :af})
    assert :missing_approval = call(:publisher, {:publish, 4})
    approve(4)
    assert :unavailable = call(:buyer, {:read, :en})
    assert :forbidden = call(:writer, {:publish, 4})
    assert :ok = call(:publisher, {:publish, 4})
    assert :unavailable = call(:guest, {:read, :af})
    assert :unavailable = call(:buyer, {:read, :fr})
    assert "<h2>Voorbeeld</h2><p>A &lt; B</p>" = call(:buyer, {:read, :af})
  end

  test "stale approvals, exact history, successor isolation and withdrawal" do
    publish()
    old = call(:auditor, :history)
    assert 3 == map_size(old.approvals[4])
    assert :immutable = call(:writer, {:cut, 4})
    assert :immutable = call(:reviewer, {:approve, 4, :content})
    successor()
    assert "<h2>Sample</h2><p>A &lt; B</p>" = call(:writer, {:review_preview, 4, :en})
    assert "<h2>Next</h2><p>A &lt; B</p>" = call(:writer, {:review_preview, 6, :en})
    assert :forbidden = call(:guest, {:review_preview, 6, :en})
    assert :stale = call(:publisher, {:publish, 4})
    assert :missing_approval = call(:publisher, {:publish, 6})
    assert "<h2>Sample</h2><p>A &lt; B</p>" = call(:buyer, {:read, :en})
    assert :ok = call(:publisher, {:withdraw, 4})
    assert :unavailable = call(:buyer, {:read, :en})
    assert :forbidden = call(:guest, :history)
    history = call(:auditor, :history)
    assert history.versions[4] == old.versions[4]
    assert history.versions[6].locales.en.text["title"] == "Next"
    assert history.withdrawn == [4]
  end

  test "withdrawal prevents reactivation even with complete approval evidence" do
    publish()
    :ok = call(:publisher, {:withdraw, 4})
    assert :stale = call(:publisher, {:publish, 4})
    assert :unavailable = call(:buyer, {:read, :af})
  end

  test "Gervaz loader passes the actor to a policy-protected Ash queue" do
    review()
    assert {1, %{results: [%Trial.Queue{id: 4, status: :review}]}, true, _} = queue(:writer)
    assert {:error, %Ash.Error.Forbidden{}} = queue(:guest)
  end
end
