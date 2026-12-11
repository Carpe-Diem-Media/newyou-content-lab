defmodule LabWeb.Desk.DataTest do
  use ExUnit.Case, async: false
  alias LabWeb.Desk.Data

  defp row(title, state, approvals \\ [], risk \\ :low) do
    %{
      version: %{title: title, author_id: "editor", risk: risk},
      summary: %{state: state, approvals: approvals}
    }
  end

  test "assignments respect scope, risk, approval and author" do
    assert Data.assigned?(%{role: :reviewer_en, id: "reviewer_en"}, row("A", :submitted))
    refute Data.assigned?(%{role: :reviewer_en, id: "reviewer_en"}, row("A", :submitted, ["en"]))
    refute Data.assigned?(%{role: :approver, id: "approver"}, row("A", :submitted))
    assert Data.assigned?(%{role: :approver, id: "approver"}, row("A", :submitted, [], :elevated))
    refute Data.assigned?(%{role: :reviewer_en, id: "editor"}, row("A", :submitted))
    refute Data.assigned?(%{role: :reviewer_af, id: "reviewer_af"}, row("A", :published))
  end

  test "search and status filter before bounded pagination" do
    rows = for n <- 1..30, do: row("Article #{n}", :submitted)
    assert length(Data.filter(rows, "ARTICLE 1", "submitted")) == 11
    assert Data.filter(rows, "article", "published") == []
    assert %{page: 3, pages: 3, entries: entries} = Data.page(rows, 99)
    assert length(entries) == 6
    assert %{page: 1, pages: 1, entries: []} = Data.page([], -1)
  end
end
