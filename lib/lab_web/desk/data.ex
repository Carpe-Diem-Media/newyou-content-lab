defmodule LabWeb.Desk.Data do
  @moduledoc false
  @size 12

  def rows(actor) do
    for article <- Lab.Content.list(actor),
        version <- Lab.Content.versions(actor, article.id),
        summary = Lab.Publishing.summary(actor, version.id),
        is_map(summary) do
      %{article: article, version: version, summary: summary}
    end
  end

  def assigned?(%{role: role, id: id}, %{version: version, summary: summary}) do
    scope =
      case role do
        :reviewer_en -> "en"
        :reviewer_af -> "af"
        :approver -> "risk"
        _ -> nil
      end

    scope != nil and version.author_id != id and summary.state == :submitted and
      (scope != "risk" or version.risk == :elevated) and scope not in summary.approvals
  end

  def assigned?(_, _), do: false

  def filter(rows, search, state) do
    term = String.downcase(String.trim(search || ""))

    Enum.filter(rows, fn row ->
      (term == "" or String.contains?(String.downcase(row.version.title), term)) and
        (state in [nil, "", "all"] or Atom.to_string(row.summary.state) == state)
    end)
  end

  def page(rows, requested) do
    max_page = max(1, div(length(rows) + @size - 1, @size))
    page = min(max(requested, 1), max_page)

    %{
      entries: Enum.slice(rows, (page - 1) * @size, @size),
      page: page,
      pages: max_page,
      total: length(rows)
    }
  end
end
