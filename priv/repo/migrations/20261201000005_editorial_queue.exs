defmodule Lab.Repo.Migrations.EditorialQueue do
  use Ecto.Migration

  def change do
    execute """
            CREATE VIEW editorial_queue AS
              SELECT v.id,v.article_id,v.title,v.risk,v.author_id,v.revision,v.inserted_at,e.due_at,
               COALESCE(e.approvals,'{}'::text[]) AS approvals,
               CASE WHEN v.revision <> a.revision AND COALESCE(e.state,'submitted') IN ('submitted','approved','scheduled','failed')
                    THEN 'stale' ELSE COALESCE(e.state,'submitted') END AS state
              FROM content_versions v JOIN content_articles a ON a.id=v.article_id
              LEFT JOIN publishing_entries e ON e.version_id=v.id
            """,
            "DROP VIEW editorial_queue"
  end
end
