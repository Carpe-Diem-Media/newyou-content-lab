defmodule Lab.QueueTest do
  use ExUnit.Case, async: false
  alias Lab.{Actor, Content, Publishing}
  alias Lab.Publishing.Queue
  alias Lab.Test.GervazQueueLoader, as: Adapter

  test "native and Gervaz numbered queues agree on scope, ordering, search, eligibility, count and denials" do
    actor = Actor.get("reviewer_af")
    editor = Actor.get("editor")
    term = "Guide " <> Ecto.UUID.generate()

    ids =
      for n <- 1..6 do
        {:ok, a} = Content.create(editor, "#{term} #{n}", :elevated)
        b = [%{"id" => Ecto.UUID.generate(), "type" => "heading", "text" => "Title", "v" => 1}]
        {:ok, _} = Content.save(editor, a.id, 0, "en", b)
        {:ok, _} = Content.save(editor, a.id, 1, "af", b)
        {:ok, v} = Content.cut(editor, a.id, 2)
        if n == 1, do: {:ok, _} = Publishing.decide(actor, v.id, :approve, "OK")

        if n == 2,
          do: {:ok, _} = Content.save(editor, a.id, 2, "af", [Map.put(hd(b), "text", "Ander")])

        v.id
      end

    q = Queue.query(actor, :queue, term, "submitted")

    for n <- 1..2 do
      assert {:ok, native} = Queue.page(q, actor, n, 2)
      assert {:ok, adapted} = Adapter.read(q, actor, n, 2)
      assert native.count == 4 and adapted.count == 4
      assert Enum.map(native.results, & &1.id) == Enum.slice(Enum.reverse(ids), (n - 1) * 2, 2)
      assert Enum.map(native.results, & &1.id) == Enum.map(adapted.results, & &1.id)
    end

    lower = Queue.query(actor, :queue, String.downcase(term), "submitted")
    assert {:ok, %{count: 4}} = Queue.page(lower, actor, 1, 2)
    assert {:ok, %{count: 4, offset: 2, results: [_, _]}} = Queue.page(q, actor, 99, 2)
    guest = Actor.get("guest")
    assert {:error, %Ash.Error.Forbidden{}} = Queue.page(q, guest, 1, 2)
    assert {:error, %Ash.Error.Forbidden{}} = Adapter.read(q, guest, 1, 2)
  end
end
