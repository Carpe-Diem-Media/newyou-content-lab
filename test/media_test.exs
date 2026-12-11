defmodule Lab.MediaTest do
  use ExUnit.Case, async: false
  alias Lab.Media

  defp png do
    chunk = fn type, data ->
      <<byte_size(data)::32, type::binary, data::binary, :erlang.crc32(type <> data)::32>>
    end

    <<137, 80, 78, 71, 13, 10, 26, 10>> <>
      chunk.("IHDR", <<1::32, 1::32, 8, 6, 0, 0, 0>>) <>
      chunk.("IDAT", :zlib.compress(<<0, 0, 0, 0, 0>>)) <> chunk.("IEND", <<>>)
  end

  defp attrs, do: %{alt_en: "A square", alt_af: "'n Vierkant", rights: "Synthetic"}

  test "uploads validate metadata and bytes, preserve lineage, and check eligibility" do
    editor = Lab.Actor.get("editor")
    assert {:error, :invalid_png} = Media.upload(editor, "not png", attrs())
    assert {:error, :invalid_metadata} = Media.upload(editor, png(), %{attrs() | alt_af: ""})
    assert {:error, :forbidden} = Media.upload(Lab.Actor.get("participant"), png(), attrs())
    assert {:ok, asset} = Media.upload(editor, png(), attrs())
    assert {:ok, child} = Media.derivative(editor, asset.id, png(), attrs())
    assert child.parent_id == asset.id and child.family_id == asset.family_id
    version = %{en: [%{"type" => "image", "asset" => asset.id}], af: []}
    assert Media.eligible?(version)
    assert {:ok, _} = Media.interrupt(editor, asset.id)
    refute Media.eligible?(version)
    assert {:error, :not_found} = Media.bytes(editor, asset.id, nil)
    assert {:error, :checksum_mismatch} = Media.recover(editor, asset.id, "invalid")
    assert {:ok, _} = Media.recover(editor, asset.id, png())
    assert Media.eligible?(version)
    assert {:ok, _} = Media.withdraw(editor, asset.id)
    assert {:error, _} = Media.recover(editor, asset.id, png())
    refute Media.eligible?(version)
  end

  test "private bytes are denied to participants without an active reference" do
    assert {:ok, asset} = Media.upload(Lab.Actor.get("editor"), png(), attrs())
    assert {:ok, _} = Media.bytes(Lab.Actor.get("reviewer_en"), asset.id, nil)
    assert {:error, :not_found} = Media.bytes(Lab.Actor.get("guest"), asset.id, nil)
    assert {:error, :not_found} = Media.bytes(Lab.Actor.get("participant"), asset.id, nil)
    assert Media.list(Lab.Actor.get("participant")) == []
  end
end
