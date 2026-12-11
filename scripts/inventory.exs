lines =
  for domain <- Application.fetch_env!(:lab, :ash_domains),
      resource <- Ash.Domain.Info.resources(domain) do
    actions =
      Ash.Resource.Info.actions(resource)
      |> Enum.map_join(", ", fn a -> "#{a.type} `#{a.name}`" end)

    "|`#{inspect(resource)}`|`#{AshPostgres.DataLayer.Info.table(resource)}`|#{actions}|"
  end

File.write!(
  "docs/resources.md",
  Enum.join(
    [
      "# Lab resources and actions",
      "",
      "Generated with `./lab probe run scripts/inventory.exs`. The domain modules expose the workflow commands. Only those modules construct the synthetic internal write actors.",
      "",
      "Resource|Table or view|Actions",
      "---|---|---" | lines
    ],
    "\n"
  ) <> "\n"
)

lock = Mix.Dep.Lock.read()

packages =
  for {name, {:hex, _, version, _, _, _, _, _}} <- Enum.sort(lock) do
    {:ok, metadata} = :file.consult(String.to_charlist("deps/#{name}/hex_metadata.config"))
    fields = Map.new(metadata)
    ^version = fields["version"]

    "|[#{name}](https://hex.pm/packages/#{name}/#{version})|#{version}|#{Enum.join(fields["licenses"], ", ")}|"
  end

File.write!(
  "docs/dependencies.md",
  Enum.join(
    [
      "# Dependency and licence inventory",
      "",
      "Hex package declarations, including transitive and test packages. See the committed lock for checksums and constraints. The separately vendored Builder file and its Apache-2.0 licence are in [assets/vendor](../assets/vendor/README.md). No donor NOTICE shipped with that package. Gervaz and LazyHTML are test dependencies. The build uses esbuild 0.27.3 and Tailwind CSS 4.2.1 (MIT). Browser proof used globally installed Puppeteer Core 24.43.1 (Apache-2.0) and local Chrome 158. PostgreSQL 18.6 uses the PostgreSQL licence. Elixir uses Apache-2.0 and Erlang/OTP uses Apache-2.0. No third-party binaries are redistributed here.",
      "",
      "Hex package|Version|Declared licences",
      "---|---|---" | packages
    ],
    "\n"
  ) <> "\n"
)
