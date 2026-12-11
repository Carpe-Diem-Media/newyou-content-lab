import Trial
[phase, file] = System.argv()
open(file)

case phase do
  "publish" ->
    publish()
    successor()
    %{live: 4, versions: %{4 => _, 6 => _}} = call(:auditor, :history)
    IO.puts("BEAM 1 stored published 4 and unapproved successor 6")

  "withdraw" ->
    "<h2>Sample</h2><p>A &lt; B</p>" = call(:buyer, {:read, :en})
    :unavailable = call(:guest, {:read, :en})
    :missing_approval = call(:publisher, {:publish, 6})
    :ok = call(:publisher, {:withdraw, 4})
    IO.puts("BEAM 2 read 4, denied guest and unapproved 6, withdrew 4")

  "check" ->
    :unavailable = call(:buyer, {:read, :af})

    %{live: nil, withdrawn: [4], versions: %{4 => _, 6 => _}, approvals: %{4 => evidence}} =
      call(:auditor, :history)

    3 = map_size(evidence)
    {1, %{results: rows}, true, _} = queue(:writer)
    [{4, :withdrawn}, {6, :review}] = Enum.sort(Enum.map(rows, &{&1.id, &1.status}))
    IO.puts("BEAM 3 denied delivery and rebuilt both queue rows with history intact")
end

:ok = close()
