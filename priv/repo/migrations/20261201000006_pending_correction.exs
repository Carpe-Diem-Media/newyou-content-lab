defmodule Lab.Repo.Migrations.PendingCorrection do
  use Ecto.Migration

  def change do
    alter table(:publishing_entries) do
      add :correction_reason, :text
    end
  end
end
