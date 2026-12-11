for {text, expected} <- [
      {"The green room", {:ok, "the-green-room"}},
      {"Groen wêreld", {:ok, "groen-wereld"}},
      {String.normalize("Groen wêreld", :nfd), {:ok, "groen-wereld"}},
      {"!!!", {:error, :empty}}
    ] do
  ^expected = MishkaSlug.slugify(text, locales: ["en", "af"])
  IO.inspect({text, expected})
end
