defmodule LabWeb.BuilderLiveTest do
  use ExUnit.Case, async: false

  defp socket(role \\ :editor) do
    %Phoenix.LiveView.Socket{
      assigns: %{
        __changed__: %{},
        actor: %{role: role},
        locale: "en",
        drafts: %{"en" => [], "af" => []},
        selected: nil,
        dirty: MapSet.new(),
        message: nil
      }
    }
  end

  test "adding, editing, duplicating, moving and removing preserve the other language" do
    {:noreply, socket} =
      LabWeb.BuilderLive.handle_event("add", %{"type" => "paragraph"}, socket())

    id = socket.assigns.selected

    {:noreply, socket} =
      LabWeb.BuilderLive.handle_event("change", %{"block" => %{"text" => "First"}}, socket)

    {:noreply, socket} = LabWeb.BuilderLive.handle_event("duplicate", %{"id" => id}, socket)
    duplicate = socket.assigns.selected
    assert duplicate != id
    assert Enum.map(socket.assigns.drafts["en"], & &1["text"]) == ["First", "First"]

    {:noreply, socket} =
      LabWeb.BuilderLive.handle_event("move", %{"id" => duplicate, "direction" => "up"}, socket)

    assert Enum.map(socket.assigns.drafts["en"], & &1["id"]) == [duplicate, id]
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("remove", %{"id" => id}, socket)
    assert length(socket.assigns.drafts["en"]) == 1
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("locale", %{"locale" => "af"}, socket)
    assert socket.assigns.drafts["af"] == []
    assert MapSet.member?(socket.assigns.dirty, "en")
  end

  test "drag placement accounts for removing the source and read-only roles cannot mutate" do
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("add", %{"type" => "heading"}, socket())
    first = socket.assigns.selected
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("add", %{"type" => "paragraph"}, socket)
    second = socket.assigns.selected

    {:noreply, socket} =
      LabWeb.BuilderLive.handle_event(
        "drop",
        %{"id" => first, "anchor" => second, "before" => false},
        socket
      )

    assert Enum.map(socket.assigns.drafts["en"], & &1["id"]) == [second, first]

    {:noreply, reviewer} =
      LabWeb.BuilderLive.handle_event("add", %{"type" => "heading"}, socket(:reviewer_en))

    assert reviewer.assigns.drafts["en"] == []
  end

  test "submission refuses unsaved language drafts" do
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("add", %{"type" => "heading"}, socket())
    {:noreply, socket} = LabWeb.BuilderLive.handle_event("submit", %{}, socket)
    assert socket.assigns.message =~ "Save both"
  end
end
