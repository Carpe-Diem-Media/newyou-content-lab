defmodule Lab.IndependentVerifierTest do
  use ExUnit.Case, async: false
  import Phoenix.ConnTest
  import Phoenix.LiveViewTest
  alias Lab.{Actor, Content, Media, Publishing, Repo}

  @endpoint LabWeb.Endpoint
  @editor Actor.get("editor")
  @publisher Actor.get("publisher")
  @participant Actor.get("participant")
  @reviewer_en Actor.get("reviewer_en")
  @reviewer_af Actor.get("reviewer_af")
  @approver Actor.get("approver")

  defp paragraph(text), do: block("paragraph", text)

  defp block(type, text),
    do: %{"id" => Ecto.UUID.generate(), "type" => type, "v" => 1, "text" => text}

  defp draft(risk \\ :low) do
    {:ok, article} = Content.create(@editor, "Verification #{Ecto.UUID.generate()}", risk)
    article
  end

  defp save(article, locale, blocks) do
    {:ok, updated} = Content.save(@editor, article.id, article.revision, locale, blocks)
    updated
  end

  defp cut(article) do
    {:ok, version} = Content.cut(@editor, article.id, article.revision)
    version
  end

  defp submission(risk \\ :low, english \\ [paragraph("English evidence")]) do
    article = draft(risk) |> save("en", english) |> save("af", [paragraph("Afrikaanse bewys")])
    {article, cut(article)}
  end

  defp approve(version) do
    for actor <- [@reviewer_en, @reviewer_af] do
      assert {:ok, _} = Publishing.decide(actor, version.id, :approve, "Reviewed")
    end
  end

  defp events(article, kind) do
    Publishing.history(@editor, article.id) |> Enum.filter(&(&1.kind == kind))
  end

  defp db_uuid(id), do: Ecto.UUID.dump!(id)

  defp psql(sql, params), do: Ecto.Adapters.SQL.query(Repo, sql, params)
  defp psql!(sql, params \\ []), do: Ecto.Adapters.SQL.query!(Repo, sql, params)

  defp schedule_due(version) do
    assert {:ok, _} =
             Publishing.schedule(@publisher, version.id, DateTime.add(DateTime.utc_now(), 60))

    # Set only this fixture's timestamp so worker interleavings need no wall-clock sleep.
    assert %{num_rows: 1} =
             psql!(
               "UPDATE publishing_entries SET due_at = clock_timestamp() - interval '1 second' WHERE version_id = $1",
               [db_uuid(version.id)]
             )
  end

  defp race(functions) do
    parent = self()
    ref = make_ref()

    workers =
      Enum.map(functions, fn fun ->
        Task.async(fn ->
          send(parent, {ref, self(), :ready})

          receive do
            {^ref, :start} -> fun.()
          end
        end)
      end)

    for %{pid: pid} <- workers, do: assert_receive({^ref, ^pid, :ready}, 2_000)
    Enum.each(workers, &send(&1.pid, {ref, :start}))
    Task.await_many(workers, 10_000)
  end

  defp png, do: File.read!("priv/repo/sample.png")

  defp asset do
    {:ok, asset} =
      Media.upload(@editor, png(), %{alt_en: "Square", alt_af: "Vierkant", rights: "Synthetic"})

    asset
  end

  defp image(asset), do: Map.put(block("image", "Square"), "asset", asset.id)

  defp browser(actor),
    do: Plug.Test.init_test_session(build_conn(), %{actor: actor.id, lang: "en"})

  test "drafts, decisions and delivery enforce role and exact current bilingual evidence" do
    draft = draft(:elevated)
    english = save(draft, "en", [paragraph("First locale")])
    assert {:error, :invalid} = Content.cut(@editor, english.id, english.revision)
    assert Content.versions(@editor, english.id) == []

    assert %{rows: [[0]]} =
             psql!("SELECT count(*) FROM content_locale_snapshots WHERE article_id = $1", [
               db_uuid(english.id)
             ])

    bilingual = save(english, "af", [paragraph("Tweede taal")])
    version = cut(bilingual)

    for actor <- [@participant, Actor.get("guest"), Actor.get("revoked"), Actor.get("not-a-role")] do
      assert [] = Content.list(actor)
      assert [] = Content.versions(actor, bilingual.id)
      assert {:error, :unauthorized} = Content.get(actor, bilingual.id)
      assert {:error, :unauthorized} = Content.version(actor, version.id)

      assert {:error, :unauthorized} =
               Content.save(actor, bilingual.id, bilingual.revision, "af", version.af)

      assert {:error, :unauthorized} = Content.cut(actor, bilingual.id, bilingual.revision)
      assert {:error, :forbidden} = Publishing.summary(actor, version.id)
      assert [] = Publishing.history(actor, bilingual.id)
      assert {:error, :forbidden} = Publishing.decide(actor, version.id, :approve, "Denied")
      assert {:error, :forbidden} = Publishing.publish(actor, version.id)

      assert {:error, :forbidden} =
               Publishing.schedule(actor, version.id, DateTime.add(DateTime.utc_now(), 60))

      assert {:error, :forbidden} = Publishing.cancel(actor, version.id)
      assert {:error, :forbidden} = Publishing.withdraw(actor, version.id, "Denied")
      assert {:error, :forbidden} = Publishing.retry(actor, version.id)
    end

    assert {:error, :self_review} =
             Publishing.decide(%{@reviewer_en | id: @editor.id}, version.id, :approve, "Self")

    assert [] = Publishing.history(@editor, bilingual.id)
    assert {:ok, _} = Publishing.decide(@reviewer_en, version.id, :approve, "One locale")

    assert {:error, :already_decided} =
             Publishing.decide(@reviewer_en, version.id, :approve, "Duplicate")

    assert {:error, :invalid_state} = Publishing.publish(@publisher, version.id)
    assert {:ok, _} = Publishing.decide(@reviewer_af, version.id, :approve, "Both locales")
    assert {:error, :invalid_state} = Publishing.publish(@publisher, version.id)
    assert {:ok, _} = Publishing.decide(@approver, version.id, :approve, "Risk reviewed")
    revision = save(bilingual, "en", [paragraph("Successor evidence")])
    successor = cut(revision)
    assert successor.af_id == version.af_id
    refute successor.en_id == version.en_id
    assert %{state: :stale} = Publishing.summary(@editor, version.id)
    assert %{state: :submitted, approvals: []} = Publishing.summary(@editor, successor.id)
    assert {:error, :stale} = Publishing.publish(@publisher, version.id)
    assert {:error, :not_found} = Publishing.deliver(@participant, bilingual.id, "en")
    assert {:error, :forbidden} = Publishing.deliver(@editor, bilingual.id, "en")
  end

  test "PostgreSQL rejects edits and deletes of frozen versions, snapshots and decisions" do
    {article, version} = submission()
    approve(version)

    [event_id | _] =
      psql!("SELECT id FROM publishing_events WHERE article_id = $1", [db_uuid(article.id)]).rows
      |> List.flatten()

    for {table, id} <- [
          {"content_versions", db_uuid(version.id)},
          {"content_locale_snapshots", db_uuid(version.en_id)},
          {"publishing_events", event_id}
        ] do
      assert {:error,
              %Postgrex.Error{
                postgres: %{code: :check_violation, message: "Append-only lab history"}
              }} =
               psql("UPDATE #{table} SET id = id WHERE id = $1", [id])

      assert {:error,
              %Postgrex.Error{
                postgres: %{code: :check_violation, message: "Append-only lab history"}
              }} =
               psql("DELETE FROM #{table} WHERE id = $1", [id])
    end

    asset = asset()

    assert {:error,
            %Postgrex.Error{postgres: %{message: "Immutable or invalid asset transition"}}} =
             psql("UPDATE media_assets SET rights = 'Different' WHERE id = $1", [
               db_uuid(asset.id)
             ])

    assert {:error,
            %Postgrex.Error{postgres: %{message: "Immutable or invalid asset transition"}}} =
             psql("DELETE FROM media_assets WHERE id = $1", [db_uuid(asset.id)])
  end

  test "parallel writes from one revision and duplicate publish each have one winner" do
    draft = draft()
    first = [paragraph("First candidate")]
    second = [paragraph("Second candidate")]

    saves =
      race([
        fn -> Content.save(@editor, draft.id, 0, "en", first) end,
        fn -> Content.save(@editor, draft.id, 0, "en", second) end
      ])

    assert [{:error, :conflict}] = Enum.filter(saves, &match?({:error, _}, &1))
    assert [{:ok, winner}] = Enum.filter(saves, &match?({:ok, _}, &1))
    assert winner.revision == 1
    assert winner.en in [first, second]
    assert {:ok, %{revision: 1, en: saved}} = Content.get(@editor, draft.id)
    assert saved == winner.en

    article = save(winner, "af", [paragraph("Ander taal")])
    version = cut(article)
    approve(version)

    results = race(List.duplicate(fn -> Publishing.publish(@publisher, version.id) end, 2))
    assert [{:error, :invalid_state}] = Enum.filter(results, &match?({:error, _}, &1))
    assert [{:ok, %{state: :published}}] = Enum.filter(results, &match?({:ok, _}, &1))
    assert [%{version_id: id}] = events(article, :published)
    assert id == version.id
  end

  test "worker contention creates one release, withdrawal denies delivery, and media recovery permits one retry" do
    asset = asset()
    {article, old} = submission()
    approve(old)
    assert {:ok, _} = Publishing.publish(@publisher, old.id)

    successor = article |> save("en", [image(asset)]) |> cut()
    approve(successor)
    schedule_due(successor)
    assert {:ok, _} = Media.interrupt(@editor, asset.id)
    assert [:ok, :ok] = race([&Publishing.tick/0, &Publishing.tick/0])
    assert %{state: :failed, due_at: nil} = Publishing.summary(@editor, successor.id)
    assert [_] = events(article, :failed)
    assert {:ok, %{version_id: id}} = Publishing.deliver(@participant, article.id, "en")
    assert id == old.id
    assert {:error, :forbidden} = Publishing.retry(@reviewer_en, successor.id)
    assert {:ok, _} = Media.recover(@editor, asset.id, png())

    retries = race(List.duplicate(fn -> Publishing.retry(@publisher, successor.id) end, 2))
    assert [{:ok, %{state: :published}}] = Enum.filter(retries, &match?({:ok, _}, &1))
    assert [{:error, :invalid_state}] = Enum.filter(retries, &match?({:error, _}, &1))
    assert %{state: :superseded} = Publishing.summary(@editor, old.id)
    assert [_, _] = events(article, :published)
    assert [_] = events(article, :superseded)
    assert {:error, :reason_required} = Publishing.withdraw(@publisher, successor.id, " ")
    assert {:ok, _} = Publishing.withdraw(@publisher, successor.id, "Synthetic withdrawal")
    assert {:error, :not_found} = Publishing.deliver(@participant, article.id, "af")
    assert {:error, :not_found} = Media.bytes(@participant, asset.id, article.id)
    assert :ok = Publishing.tick()
    assert %{state: :withdrawn} = Publishing.summary(@editor, successor.id)
  end

  test "cancelled and stale schedules cannot release when a scan runs" do
    {first, cancelled} = submission()
    approve(cancelled)
    schedule_due(cancelled)
    assert {:ok, _} = Publishing.cancel(@publisher, cancelled.id)

    {second, stale} = submission()
    approve(stale)
    schedule_due(stale)
    save(second, "af", [paragraph("Gewysig")])
    assert :ok = Publishing.tick()

    assert %{state: :approved, due_at: nil} = Publishing.summary(@editor, cancelled.id)
    assert %{state: :stale, due_at: nil} = Publishing.summary(@editor, stale.id)
    assert [%{actor_id: "worker"}] = events(second, :stale)
    assert [] = events(first, :published)
    assert [] = events(second, :published)
  end

  test "a scan that selected a due version respects a reschedule committed under the article lock" do
    {article, version} = submission()
    approve(version)
    schedule_due(version)
    future = DateTime.add(DateTime.utc_now(), 60)

    assert {:ok, worker} =
             Repo.transaction(fn ->
               assert {:ok, _} = Content.locked(@publisher, article.id)
               worker = Task.async(&Publishing.tick/0)

               wait_until(
                 """
                 SELECT EXISTS(
                   SELECT 1 FROM pg_locks relation_lock
                   JOIN pg_locks row_wait ON row_wait.pid = relation_lock.pid
                   WHERE relation_lock.relation = 'content_articles'::regclass
                     AND relation_lock.mode = 'RowShareLock'
                     AND row_wait.locktype = 'transactionid' AND NOT row_wait.granted
                 )
                 """,
                 "worker did not wait for the article lock"
               )

               assert {:ok, _} = Publishing.schedule(@publisher, version.id, future)
               worker
             end)

    assert :ok = Task.await(worker)
    assert %{state: :scheduled, due_at: ^future} = Publishing.summary(@editor, version.id)
    assert [] = events(article, :published)
    schedule_due(version)
    assert [:ok, :ok] = race([&Publishing.tick/0, &Publishing.tick/0])
    assert [%{actor_id: "worker"}] = events(article, :published)
  end

  test "rolling back successor activation restores the old release and leaves no new events" do
    {article, old} = submission()
    approve(old)
    assert {:ok, _} = Publishing.publish(@publisher, old.id)
    new = article |> save("en", [paragraph("New revision")]) |> cut()
    approve(new)
    before = Publishing.history(@editor, article.id)

    assert {:error,
            %Postgrex.Error{
              postgres: %{code: :unique_violation, constraint: "publishing_one_active"}
            }} =
             psql("UPDATE publishing_entries SET state = 'published' WHERE version_id = $1", [
               db_uuid(new.id)
             ])

    assert {:error, :injected_abort} =
             Repo.transaction(fn ->
               assert {:ok, %{state: :published}} = Publishing.publish(@publisher, new.id)
               assert {:ok, %{id: id}} = Publishing.active(@editor, article.id)
               assert id == new.id
               Repo.rollback(:injected_abort)
             end)

    assert %{state: :published} = Publishing.summary(@editor, old.id)
    assert %{state: :approved} = Publishing.summary(@editor, new.id)
    assert Publishing.history(@editor, article.id) == before
  end

  defp wait_until(sql, reason),
    do: wait_until(sql, reason, System.monotonic_time(:millisecond) + 3_000)

  defp wait_until(sql, reason, deadline) do
    %{rows: [[ready]]} = psql!(sql)

    cond do
      ready ->
        :ok

      System.monotonic_time(:millisecond) >= deadline ->
        flunk(reason)

      true ->
        Process.sleep(15)
        wait_until(sql, reason, deadline)
    end
  end

  test "killing a worker during successor activation rolls back and a later scan resumes it" do
    {article, old} = submission()
    approve(old)
    assert {:ok, _} = Publishing.publish(@publisher, old.id)
    new = article |> save("en", [paragraph("After interruption")]) |> cut()
    approve(new)
    schedule_due(new)
    before = Publishing.history(@editor, article.id)

    assert {:ok, :released_lock} =
             Repo.transaction(fn ->
               psql!("LOCK TABLE publishing_events IN SHARE MODE")
               {worker, monitor} = spawn_monitor(fn -> Publishing.tick() end)

               try do
                 wait_until(
                   """
                   SELECT EXISTS(
                     SELECT 1 FROM pg_locks
                     WHERE relation = 'publishing_events'::regclass
                       AND mode = 'RowExclusiveLock' AND NOT granted
                   )
                   """,
                   "worker did not reach event insert"
                 )

                 Process.exit(worker, :kill)
                 assert_receive {:DOWN, ^monitor, :process, ^worker, :killed}, 2_000
               after
                 if Process.alive?(worker), do: Process.exit(worker, :kill)
               end

               :released_lock
             end)

    # A row lock acts as a barrier for the killed connection's database rollback.
    assert {:ok, _} =
             Repo.transaction(fn -> assert {:ok, _} = Content.locked(@publisher, article.id) end)

    assert %{state: :published} = Publishing.summary(@editor, old.id)
    assert %{state: :scheduled} = Publishing.summary(@editor, new.id)
    assert Publishing.history(@editor, article.id) == before
    assert :ok = Publishing.tick()
    assert :ok = Publishing.tick()
    assert %{state: :superseded} = Publishing.summary(@editor, old.id)
    assert %{state: :published} = Publishing.summary(@editor, new.id)

    assert [%{actor_id: "worker"}] =
             events(article, :published) |> Enum.filter(&(&1.version_id == new.id))
  end

  test "private media HTTP serves only exact active image references and declines other actor sessions" do
    asset = asset()
    unrelated = asset()
    {article, version} = submission(:low, [image(asset)])
    path = "/assets/private/#{asset.id}?article=#{article.id}"
    assert response(get(browser(@participant), path), 404) == "Not found"
    assert response(get(browser(@reviewer_en), path), 200) == png()
    approve(version)
    assert {:ok, _} = Publishing.publish(@publisher, version.id)

    delivered = get(browser(@participant), path)
    assert response(delivered, 200) == png()
    assert ["private, no-store"] = Plug.Conn.get_resp_header(delivered, "cache-control")
    assert ["nosniff"] = Plug.Conn.get_resp_header(delivered, "x-content-type-options")

    for actor <- [Actor.get("guest"), Actor.get("revoked")] do
      assert response(get(browser(actor), path), 404) == "Not found"
    end

    assert response(
             get(browser(@participant), "/assets/private/#{unrelated.id}?article=#{article.id}"),
             404
           )

    assert response(
             get(
               browser(@participant),
               "/assets/private/#{asset.id}?article=#{Ecto.UUID.generate()}"
             ),
             404
           )

    assert response(get(browser(@participant), "/assets/private/#{asset.id}"), 404)

    assert {:ok, _} = Media.withdraw(@editor, asset.id)
    assert {:error, :not_found} = Publishing.deliver(@participant, article.id, "en")
    assert response(get(browser(@participant), path), 404)
  end

  test "malformed article references on the media endpoint receive a generic denial" do
    asset = asset()
    conn = get(browser(@participant), "/assets/private/#{asset.id}?article=invalid-id")
    assert response(conn, 404) == "Not found"
  end

  test "only the registered block schema persists, and rendering escapes text at the boundary" do
    draft = draft()

    invalid = [
      block("unknown", "Unregistered field"),
      Map.put(paragraph("Extra field"), "extra", "forged"),
      Map.put(paragraph("New schema"), "v", 2),
      paragraph("<strong>Markup</strong>"),
      paragraph("`example()`"),
      Map.put(block("link", "Non-HTTPS scheme"), "url", "data:text/plain,synthetic"),
      Map.put(block("image", "External reference"), "asset", "https://example.invalid/image.png")
    ]

    for item <- invalid do
      assert {:error, :invalid} = Content.save(@editor, draft.id, draft.revision, "en", [item])
    end

    duplicate = paragraph("Duplicate")

    assert {:error, :invalid} =
             Content.save(@editor, draft.id, draft.revision, "en", [duplicate, duplicate])

    assert {:ok, %{revision: 0, en: []}} = Content.get(@editor, draft.id)

    rendered =
      render_component(&LabWeb.Blocks.render_blocks/1,
        article_id: draft.id,
        locale: "en",
        blocks: [
          paragraph("<strong>Inert text</strong>"),
          Map.put(block("link", "Non-HTTPS scheme"), "url", "data:text/plain,synthetic"),
          Map.put(
            block("image", "External reference"),
            "asset",
            "https://example.invalid/image.png"
          )
        ]
      )

    assert rendered =~ "&lt;strong&gt;Inert text&lt;/strong&gt;"
    refute rendered =~ "<strong>"
    refute rendered =~ "href="
    refute rendered =~ "<img"
  end

  test "connected LiveViews protect staff mounts and ignore client-supplied roles and approval scope" do
    {article, version} = submission(:elevated)
    version_path = "/versions/#{version.id}"
    assert {:error, {:redirect, %{to: "/reading"}}} = live(browser(@participant), version_path)

    assert {:error, {:redirect, %{to: "/reading"}}} =
             live(browser(Actor.get("revoked")), "/edit/#{article.id}")

    {:ok, reader, html} = live(browser(@participant), "/read/#{article.id}")
    refute html =~ "English evidence"

    {:ok, editor_view, _} = live(browser(@editor), version_path)

    assert render_click(editor_view, "act", %{"command" => "approve", "role" => "approver"}) =~
             "Action declined"

    assert [] = events(article, :approve)

    {:ok, en_view, _} = live(browser(@reviewer_en), version_path)
    render_click(en_view, "locale", %{"locale" => "af"})

    refute has_element?(en_view, "#review-decision")
    assert has_element?(en_view, "#review-comparison", "English")

    assert render_click(en_view, "act", %{"command" => "approve", "locale" => "en"}) =~
             "Action declined"

    assert [] = events(article, :approve)
    render_click(en_view, "locale", %{"locale" => "en"})

    assert render_click(en_view, "act", %{
             "command" => "approve",
             "locale" => "af",
             "role" => "approver"
           }) =~
             "Decision recorded"

    assert %{state: :submitted, approvals: ["en"]} = Publishing.summary(@editor, version.id)

    assert {:ok, _} = Publishing.decide(@reviewer_af, version.id, :approve, "AF")
    assert {:ok, _} = Publishing.decide(@approver, version.id, :approve, "Risk")
    assert {:ok, _} = Publishing.publish(@publisher, version.id)
    send(reader.pid, :refresh)
    assert render(reader) =~ "English evidence"
    assert render_click(reader, "locale", %{"code" => "af"}) =~ "Afrikaanse bewys"

    assert {:ok, _} = Publishing.withdraw(@publisher, version.id, "Synthetic")
    send(reader.pid, :refresh)
    refute render(reader) =~ "Afrikaanse bewys"
  end

  test "both reviewers compare safely and only the assigned scope receives their decision" do
    {article, v} = submission(:elevated)

    for {actor, own, other} <- [{@reviewer_en, "en", "af"}, {@reviewer_af, "af", "en"}] do
      {:ok, view, _} = live(browser(actor), "/versions/#{v.id}")
      assert has_element?(view, "article[lang=#{own}]")
      assert has_element?(view, "#review-decision[data-scope=#{own}]")
      render_click(view, "locale", %{"locale" => other})
      assert has_element?(view, "article[lang=#{other}]")
      refute has_element?(view, "#review-decision")
      before = Publishing.history(@editor, article.id)

      for op <- ~w(approve changes reject) do
        assert render_click(view, "act", %{
                 "command" => op,
                 "note" => "Injected",
                 "locale" => own,
                 "role" => "approver"
               }) =~ "Action declined"
      end

      assert Publishing.history(@editor, article.id) == before
      view |> element("#review-comparison button") |> render_click()
      view |> form("#review-decision", command: "approve", note: "Reviewed") |> render_submit()
      assert own in Publishing.summary(@editor, v.id).approvals
    end

    assert %{state: :submitted} = Publishing.summary(@editor, v.id)
    {:ok, risk, _} = live(browser(@approver), "/versions/#{v.id}")
    render_click(risk, "locale", %{"locale" => "af"})
    assert has_element?(risk, "#review-decision[data-scope=risk]")
    risk |> form("#review-decision", command: "approve") |> render_submit()
    assert %{state: :approved} = Publishing.summary(@editor, v.id)
    assert {:error, _} = Publishing.active(@editor, article.id)
  end

  test "overview counts the latest draft and links the earlier live revision separately" do
    {article, v} = submission()
    approve(v)
    assert {:ok, _} = Publishing.publish(@publisher, v.id)
    next = save(article, "en", [paragraph("Successor")])
    {:ok, desk, _} = live(browser(@editor), "/?" <> URI.encode_query(search: article.title))
    assert has_element?(desk, ".overview-bar a[href*='state=draft'] strong", "1")
    assert has_element?(desk, ".overview-bar a[href*='state=published'] strong", "0")
    assert has_element?(desk, ".item-title small", "Revision #{next.revision}")

    assert has_element?(
             desk,
             ".item-title small a[href*='#{v.id}']",
             "Live revision #{v.revision}"
           )
  end
end
