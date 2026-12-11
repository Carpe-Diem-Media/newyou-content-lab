defmodule Lab.Repo.Migrations.GuardHistory do
  use Ecto.Migration

  def change do
    execute """
            CREATE FUNCTION immutable_record() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN RAISE EXCEPTION 'Append-only lab history' USING ERRCODE='23514'; END $$;
            """,
            "DROP FUNCTION immutable_record()"

    for table <- ~w(content_versions content_locale_snapshots publishing_events) do
      execute "CREATE TRIGGER immutable_guard BEFORE UPDATE OR DELETE ON #{table} FOR EACH ROW EXECUTE FUNCTION immutable_record()",
              "DROP TRIGGER immutable_guard ON #{table}"
    end

    create unique_index(:content_versions, [:article_id, :id])

    for table <- ~w(publishing_entries publishing_events) do
      execute "ALTER TABLE #{table} ADD CONSTRAINT subject_fk FOREIGN KEY (article_id,version_id) REFERENCES content_versions(article_id,id)",
              "ALTER TABLE #{table} DROP CONSTRAINT subject_fk"
    end

    create constraint(:publishing_entries, :scheduled_time,
             check: "(state='scheduled') = (due_at IS NOT NULL)"
           )

    create constraint(:publishing_entries, :eligible_release,
             check:
               "state NOT IN ('approved','scheduled','published') OR approvals @> ARRAY['en','af']::text[]"
           )

    for table <- [:content_articles, :content_versions] do
      alter table(table) do
        add :kind, :text, null: false, default: "article"
      end

      create constraint(table, :content_type, check: "kind IN ('article','education')")
    end
  end
end
