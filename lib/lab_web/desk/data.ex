defmodule LabWeb.Desk.Data do
  @moduledoc false
  @size 12

  def review_scope(:reviewer_en), do: "en"
  def review_scope(:reviewer_af), do: "af"
  def review_scope(:approver), do: "risk"
  def review_scope(_), do: nil

  def assigned?(%{role: role, id: id}, %{version: version, summary: summary}) do
    scope = review_scope(role)

    scope != nil and version.author_id != id and summary.state == :submitted and
      (scope != "risk" or version.risk == :elevated) and scope not in summary.approvals
  end

  def assigned?(_, _), do: false

  def status_label(value, lang) do
    translations = %{
      submitted: {"Submitted", "Ingedien"},
      approved: {"Approved", "Goedgekeur"},
      rejected: {"Rejected", "Afgekeur"},
      changes_requested: {"Changes requested", "Veranderinge versoek"},
      scheduled: {"Scheduled", "Geskeduleer"},
      published: {"Published", "Gepubliseer"},
      withdrawn: {"Withdrawn", "Teruggetrek"},
      superseded: {"Superseded", "Vervang"},
      failed: {"Failed", "Misluk"},
      stale: {"Outdated", "Verouderd"},
      approve: {"Approved", "Goedgekeur"},
      reject: {"Rejected", "Afgekeur"},
      request_changes: {"Changes requested", "Veranderinge versoek"},
      correction: {"Correction", "Regstelling"},
      withdrawal: {"Withdrawal", "Terugtrekking"}
    }

    {en, af} =
      Map.get(
        translations,
        value,
        {to_string(value) |> String.replace("_", " ") |> String.capitalize(),
         to_string(value) |> String.replace("_", " ") |> String.capitalize()}
      )

    LabWeb.UI.t(lang, en, af)
  end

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
