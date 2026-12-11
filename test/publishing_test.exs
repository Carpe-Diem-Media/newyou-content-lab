defmodule Lab.PublishingTest do
  use ExUnit.Case, async: false
  alias Lab.{Actor, Content, Publishing}

  defp actor(name), do: Actor.get(name)

  defp blocks(text),
    do: [%{"id" => Ash.UUID.generate(), "type" => "paragraph", "v" => 1, "text" => text}]

  defp version(risk \\ :low) do
    editor = actor("editor")
    {:ok, article} = Content.create(editor, "Title", risk)
    {:ok, article} = Content.save(editor, article.id, article.revision, "en", blocks("English"))
    {:ok, article} = Content.save(editor, article.id, article.revision, "af", blocks("Afrikaans"))
    {:ok, version} = Content.cut(editor, article.id, article.revision)
    {article, version}
  end

  defp approve(version) do
    assert {:ok, _} = Publishing.decide(actor("reviewer_en"), version.id, :approve, "English")
    assert {:ok, _} = Publishing.decide(actor("reviewer_af"), version.id, :approve, "Afrikaans")
  end

  test "scoped approvals, risk approval, publication and withdrawal" do
    {article, version} = version(:elevated)
    assert {:error, _} = Publishing.publish(actor("publisher"), version.id)
    approve(version)
    assert %{state: :submitted} = Publishing.summary(actor("editor"), version.id)
    assert {:ok, _} = Publishing.decide(actor("approver"), version.id, :approve, "Risk")

    assert %{state: :approved, approvals: ["en", "af", "risk"]} =
             Publishing.summary(actor("editor"), version.id)

    assert {:ok, _} = Publishing.publish(actor("publisher"), version.id)

    assert {:ok, %{version_id: id, blocks: [_]}} =
             Publishing.deliver(actor("participant"), article.id, "af")

    assert id == version.id
    assert {:error, _} = Publishing.deliver(actor("guest"), article.id, "en")
    assert {:ok, _} = Publishing.withdraw(actor("publisher"), version.id, "Outdated")
    assert {:error, _} = Publishing.deliver(actor("participant"), article.id, "en")
    assert Enum.any?(Publishing.history(actor("editor"), article.id), &(&1.kind == :withdrawn))
  end

  test "editing a draft invalidates a submitted version" do
    {article, version} = version()
    approve(version)

    assert {:ok, _} =
             Content.save(actor("editor"), article.id, article.revision, "en", blocks("Changed"))

    assert %{state: :stale} = Publishing.summary(actor("editor"), version.id)
    assert {:error, :stale} = Publishing.publish(actor("publisher"), version.id)
    assert %{state: :stale} = Publishing.summary(actor("editor"), version.id)
    assert {:error, _} = Publishing.deliver(actor("participant"), article.id, "en")
  end

  test "schedule can be rescheduled and cancelled" do
    {_article, version} = version()
    approve(version)
    due = DateTime.add(DateTime.utc_now(), 3600, :second)
    assert {:ok, _} = Publishing.schedule(actor("publisher"), version.id, due)

    assert {:ok, _} =
             Publishing.schedule(actor("publisher"), version.id, DateTime.add(due, 60, :second))

    assert {:ok, _} = Publishing.cancel(actor("publisher"), version.id)
    assert %{state: :approved, due_at: nil} = Publishing.summary(actor("editor"), version.id)
    assert :ok = Publishing.tick()
  end

  test "rejection and request changes are terminal for a submission" do
    for decision <- [:reject, :request_changes] do
      {_article, version} = version()

      assert {:ok, _} =
               Publishing.decide(actor("reviewer_en"), version.id, decision, "Needs work")

      assert {:error, _} = Publishing.decide(actor("reviewer_af"), version.id, :approve, nil)
      assert {:error, _} = Publishing.publish(actor("publisher"), version.id)
    end
  end
end
