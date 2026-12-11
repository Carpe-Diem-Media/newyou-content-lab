defmodule Lab.Repo.Migrations.CreatePublishing do
  use Ecto.Migration

  def change do
    create table(:publishing_entries, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :version_id, :uuid, null: false
      add :article_id, :uuid, null: false
      add :state, :text, null: false
      add :approvals, {:array, :text}, null: false, default: []
      add :due_at, :utc_datetime_usec
      add :reason, :text
      add :inserted_at, :utc_datetime_usec, null: false
      add :updated_at, :utc_datetime_usec, null: false
    end

    create unique_index(:publishing_entries, [:version_id])

    create unique_index(:publishing_entries, [:article_id],
             where: "state = 'published'",
             name: :publishing_one_active
           )

    create index(:publishing_entries, [:state, :due_at])

    create table(:publishing_events, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :article_id, :uuid, null: false
      add :version_id, :uuid, null: false
      add :kind, :text, null: false
      add :actor_id, :text, null: false
      add :reason, :text
      add :inserted_at, :utc_datetime_usec, null: false
    end

    create index(:publishing_events, [:article_id, :inserted_at])
  end
end
