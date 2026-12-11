defmodule Lab.Repo.Migrations.CreateMedia do
  use Ecto.Migration

  def change do
    create table(:media_assets, primary_key: false) do
      add :id, :uuid, primary_key: true
      add :family_id, :uuid, null: false
      add :parent_id, references(:media_assets, type: :uuid)
      add :kind, :text, null: false
      add :bytes, :binary
      add :checksum, :text, null: false
      add :alt_en, :text, null: false
      add :alt_af, :text, null: false
      add :rights, :text, null: false
      add :status, :text, null: false
      add :inserted_at, :utc_datetime_usec, null: false
    end

    create constraint(:media_assets, :valid_image,
             check:
               "kind in ('master','version','derivative') and ((kind='master')=(parent_id is null)) and status in ('usable','failed','withdrawn') and (status <> 'usable' or bytes is not null) and (bytes is null or encode(sha256(bytes),'hex') = checksum)"
           )

    execute """
            CREATE FUNCTION media_guard() RETURNS trigger LANGUAGE plpgsql AS $$
            BEGIN
              IF OLD.status = 'withdrawn' OR (to_jsonb(OLD) - 'bytes' - 'status') IS DISTINCT FROM (to_jsonb(NEW) - 'bytes' - 'status')
                OR NOT ((OLD.status = 'usable' AND NEW.status IN ('failed','withdrawn')) OR (OLD.status='failed' AND NEW.status IN ('usable','withdrawn'))) THEN
                RAISE EXCEPTION 'Immutable or invalid asset transition';
              END IF;
              RETURN NEW;
            END $$;
            """,
            "DROP FUNCTION media_guard()"

    execute "CREATE TRIGGER guard_media BEFORE UPDATE OR DELETE ON media_assets FOR EACH ROW EXECUTE FUNCTION media_guard()",
            "DROP TRIGGER guard_media ON media_assets"

    create index(:media_assets, [:family_id])
  end
end
