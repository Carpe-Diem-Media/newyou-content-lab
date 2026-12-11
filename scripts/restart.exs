alias Lab.{Actor, Content, Publishing, Media}
editor = Actor.get("editor")
participant = Actor.get("participant")
publisher = Actor.get("publisher")
[phase, path] = System.argv()

block = fn word ->
  %{"type" => "paragraph", "v" => 1, "id" => Ecto.UUID.generate(), "text" => word}
end

case phase do
  "prepare" ->
    {:ok, img} =
      Media.upload(editor, File.read!("priv/repo/sample.png"), %{
        alt_en: "Pattern",
        alt_af: "Patroon",
        rights: "Synthetic"
      })

    image = Map.merge(block.("Pattern"), %{"type" => "image", "asset" => img.id})
    {:ok, a} = Content.create(editor, "Cold start", :low)
    {:ok, _} = Content.save(editor, a.id, 0, "en", [block.("Restart evidence"), image])
    {:ok, _} = Content.save(editor, a.id, 1, "af", [block.("Herbegin")])
    {:ok, v} = Content.cut(editor, a.id, 2)

    for role <- ~w(reviewer_en reviewer_af),
        do: {:ok, _} = Publishing.decide(Actor.get(role), v.id, :approve, "Checked")

    {:ok, _} = Publishing.schedule(publisher, v.id, DateTime.add(DateTime.utc_now(), 1))
    File.write!(path, Enum.join([a.id, v.id, img.id], "\n"))
    IO.puts("BEAM 1 persisted exact approved schedule and media")

  "activate" ->
    [a, v, img] = File.read!(path) |> String.split("\n")
    %{state: :scheduled} = Publishing.summary(editor, v)
    {:ok, _} = Lab.Scheduler.start_link([])
    :sys.get_state(Lab.Scheduler)
    {:ok, %{version_id: ^v}} = Publishing.deliver(participant, a, "en")
    {:ok, _} = Media.bytes(participant, img, a)
    {:ok, _} = Content.save(editor, a, 2, "en", [block.("Next")])
    {:ok, _} = Content.cut(editor, a, 3)
    IO.puts("BEAM 2 activated schedule after restart and stored an unapproved successor")

  "withdraw" ->
    [a, v, _] = File.read!(path) |> String.split("\n")
    {:ok, %{version_id: ^v}} = Publishing.deliver(participant, a, "af")
    {:ok, _} = Publishing.withdraw(publisher, v, "Synthetic withdrawal")
    IO.puts("BEAM 3 found original active and withdrew it")

  "verify" ->
    [a, v, img] = File.read!(path) |> String.split("\n")
    {:error, _} = Publishing.deliver(participant, a, "en")
    {:error, _} = Media.bytes(participant, img, a)
    [%{revision: 3}, %{id: ^v, revision: 2}] = Content.versions(editor, a)

    [%{kind: :withdrawn}, %{kind: :published, actor_id: "worker"} | _] =
      Publishing.history(editor, a)

    IO.puts("BEAM 4 denied content and media and reconstructed versions and history")
end
