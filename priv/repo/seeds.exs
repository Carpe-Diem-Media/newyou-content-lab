alias Lab.{Content, Actor, Publishing, Media}
editor = Actor.get("editor")
publisher = Actor.get("publisher")

block = fn type, text ->
  %{"type" => type, "id" => Ecto.UUID.generate(), "v" => 1, "text" => text}
end

if Content.list(editor) == [] do
  {:ok, asset} =
    Media.upload(editor, File.read!(Path.join(__DIR__, "sample.png")), %{
      alt_en: "Orange and green woven bands",
      alt_af: "Oranje en groen geweefde bande",
      rights: "Synthetic geometry generated for this lab"
    })

  for {title, en, af, state} <- [
        {"A pocket field guide", "Start with a familiar place", "Begin by ’n bekende plek",
         :published},
        {"The morning notebook", "A new page each morning", "Elke oggend ’n nuwe bladsy",
         :scheduled},
        {"An index of colours", "Look for a single colour", "Soek net een kleur", :approved},
        {"The neighbourhood archive", "A map of shared memories",
         "’n Kaart van gedeelde herinneringe", :submitted},
        {"A walk beside the river", "Follow the water", "Volg die water", :partial},
        {"Printing a small edition", "Make a folded booklet", "Maak ’n gevoude boekie", :draft}
      ] do
    {:ok, a} = Content.create(editor, title, if(state == :partial, do: :elevated, else: :low))

    blocks = [
      block.("heading", en),
      block.(
        "paragraph",
        "Choose one detail and describe what you see. Sketch its outline before adding colour."
      ),
      block.("quote", "What changes when you return tomorrow?"),
      block.(
        "list",
        "Record the date and place.\nAdd a short caption.\nKeep the original sketch."
      )
    ]

    blocks =
      if state == :published,
        do: List.insert_at(blocks, 2, Map.put(block.("image", asset.alt_en), "asset", asset.id)),
        else: blocks

    {:ok, _} = Content.save(editor, a.id, 0, "en", blocks)

    if state != :draft do
      af_blocks = [
        block.("heading", af),
        block.(
          "paragraph",
          "Kies een detail en beskryf wat jy sien. Skets die buitelyn voordat jy kleur byvoeg."
        ),
        block.("quote", "Wat verander wanneer jy môre terugkeer?"),
        block.(
          "list",
          "Teken die datum en plek aan.\nVoeg ’n kort byskrif by.\nBewaar die oorspronklike skets."
        )
      ]

      {:ok, _} = Content.save(editor, a.id, 1, "af", af_blocks)
      {:ok, v} = Content.cut(editor, a.id, 2)

      if state != :submitted do
        {:ok, _} = Publishing.decide(Actor.get("reviewer_en"), v.id, :approve, "English checked")

        if state != :partial,
          do:
            {:ok, _} =
              Publishing.decide(Actor.get("reviewer_af"), v.id, :approve, "Afrikaans nagegaan")
      end

      if state == :published, do: {:ok, _} = Publishing.publish(publisher, v.id)

      if state == :scheduled,
        do:
          {:ok, _} = Publishing.schedule(publisher, v.id, DateTime.add(DateTime.utc_now(), 86400))
    end
  end
end

IO.puts("Synthetic fixtures available")
