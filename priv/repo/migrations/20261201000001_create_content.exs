defmodule Lab.Repo.Migrations.CreateContent do
  use Ecto.Migration

  def change do
    create table(:content_articles, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:title, :text, null: false)
      add(:risk, :text, null: false)
      add(:author_id, :text, null: false)
      add(:revision, :bigint, null: false, default: 0)
      add(:en, {:array, :map}, null: false, default: [])
      add(:af, {:array, :map}, null: false, default: [])
      add(:en_revision, :bigint)
      add(:af_revision, :bigint)
      add(:en_author_id, :text)
      add(:af_author_id, :text)
      timestamps(type: :utc_datetime_usec)
    end

    create(constraint(:content_articles, :article_risk, check: "risk IN ('low', 'elevated')"))
    create(constraint(:content_articles, :article_revision, check: "revision >= 0"))

    create table(:content_locale_snapshots, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:article_id, references(:content_articles, type: :uuid), null: false)
      add(:locale, :text, null: false)
      add(:digest, :text, null: false)
      add(:blocks, {:array, :map}, null: false)
      add(:source_revision, :bigint, null: false)
      add(:source_author_id, :text, null: false)
      add(:inserted_at, :utc_datetime_usec, null: false)
    end

    create(
      constraint(:content_locale_snapshots, :snapshot_locale, check: "locale IN ('en', 'af')")
    )

    create(unique_index(:content_locale_snapshots, [:article_id, :locale, :digest]))

    create table(:content_versions, primary_key: false) do
      add(:id, :uuid, primary_key: true)
      add(:article_id, references(:content_articles, type: :uuid), null: false)
      add(:revision, :bigint, null: false)
      add(:title, :text, null: false)
      add(:risk, :text, null: false)
      add(:author_id, :text, null: false)
      add(:en, {:array, :map}, null: false)
      add(:af, {:array, :map}, null: false)
      add(:en_id, references(:content_locale_snapshots, type: :uuid), null: false)
      add(:af_id, references(:content_locale_snapshots, type: :uuid), null: false)
      add(:inserted_at, :utc_datetime_usec, null: false)
    end

    create(unique_index(:content_versions, [:article_id, :revision]))
    create(constraint(:content_versions, :version_risk, check: "risk IN ('low', 'elevated')"))
  end
end
