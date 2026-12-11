defmodule Lab.Content.Access do
  use Ash.Policy.SimpleCheck
  def describe(opts), do: "content access #{inspect(opts)}"

  def match?(actor, _context, opts) do
    case opts[:access] do
      :read ->
        Lab.Actor.staff?(actor) or (is_map(actor) and actor[:role] in [:worker, :content_writer])

      :write ->
        is_map(actor) and actor[:role] == :content_writer
    end
  end
end

defmodule Lab.Content.ValidDraft do
  use Ash.Resource.Validation

  def validate(changeset, _opts, context) do
    expected = Ash.Changeset.get_argument(changeset, :expected_revision)
    changed = Enum.filter([:en, :af], &Map.has_key?(changeset.attributes, &1))

    case changed do
      [locale] ->
        blocks = Ash.Changeset.get_attribute(changeset, locale)

        source_revision =
          Ash.Changeset.get_attribute(changeset, String.to_existing_atom("#{locale}_revision"))

        source_author =
          Ash.Changeset.get_attribute(changeset, String.to_existing_atom("#{locale}_author_id"))

        if expected == changeset.data.revision and Lab.Content.Blocks.valid?(blocks) and
             source_revision == expected + 1 and source_author == context.actor.id do
          :ok
        else
          {:error, field: locale, message: "invalid draft or revision"}
        end

      _ ->
        {:error, field: :revision, message: "exactly one locale is required"}
    end
  end
end

defmodule Lab.Content.Article do
  use Ash.Resource,
    otp_app: :lab,
    domain: Lab.Content,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table("content_articles")
    repo(Lab.Repo)
  end

  actions do
    defaults([:read])

    create :start_draft do
      accept([:kind, :title, :risk, :author_id])
    end

    update :save do
      accept([:en, :af, :en_revision, :af_revision, :en_author_id, :af_author_id])
      argument(:expected_revision, :integer, allow_nil?: false)
      validate(Lab.Content.ValidDraft)
      change(optimistic_lock(:revision))
      require_atomic?(false)
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if({Lab.Content.Access, access: :read})
    end

    policy action_type([:create, :update]) do
      authorize_if({Lab.Content.Access, access: :write})
    end
  end

  attributes do
    uuid_primary_key(:id)

    attribute(:kind, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:article, :education]]
    )

    attribute(:title, :string, allow_nil?: false, public?: true)

    attribute(:risk, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:low, :elevated]]
    )

    attribute(:author_id, :string, allow_nil?: false, public?: true)
    attribute(:revision, :integer, allow_nil?: false, default: 0, public?: true)
    attribute(:en, {:array, :map}, allow_nil?: false, default: [], public?: true)
    attribute(:af, {:array, :map}, allow_nil?: false, default: [], public?: true)
    attribute(:en_revision, :integer, public?: true)
    attribute(:af_revision, :integer, public?: true)
    attribute(:en_author_id, :string, public?: true)
    attribute(:af_author_id, :string, public?: true)
    create_timestamp(:inserted_at, type: :utc_datetime_usec)
    update_timestamp(:updated_at, type: :utc_datetime_usec, public?: true)
  end
end

defmodule Lab.Content.LocaleSnapshot do
  use Ash.Resource,
    otp_app: :lab,
    domain: Lab.Content,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table("content_locale_snapshots")
    repo(Lab.Repo)
  end

  actions do
    defaults([:read])

    create :freeze_locale do
      accept([:article_id, :locale, :digest, :blocks, :source_revision, :source_author_id])
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if({Lab.Content.Access, access: :read})
    end

    policy action_type(:create) do
      authorize_if({Lab.Content.Access, access: :write})
    end
  end

  attributes do
    uuid_primary_key(:id)
    attribute(:article_id, :uuid, allow_nil?: false, public?: true)
    attribute(:locale, :string, allow_nil?: false, public?: true)
    attribute(:digest, :string, allow_nil?: false, public?: true)
    attribute(:blocks, {:array, :map}, allow_nil?: false, public?: true)
    attribute(:source_revision, :integer, allow_nil?: false, public?: true)
    attribute(:source_author_id, :string, allow_nil?: false, public?: true)
    create_timestamp(:inserted_at, type: :utc_datetime_usec, public?: true)
  end
end

defmodule Lab.Content.Version do
  use Ash.Resource,
    otp_app: :lab,
    domain: Lab.Content,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table("content_versions")
    repo(Lab.Repo)
  end

  actions do
    defaults([:read])

    create :submit_version do
      accept([:kind, :article_id, :revision, :title, :risk, :author_id, :en, :af, :en_id, :af_id])
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if({Lab.Content.Access, access: :read})
    end

    policy action_type(:create) do
      authorize_if({Lab.Content.Access, access: :write})
    end
  end

  attributes do
    uuid_primary_key(:id)
    attribute(:article_id, :uuid, allow_nil?: false, public?: true)
    attribute(:revision, :integer, allow_nil?: false, public?: true)

    attribute(:kind, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:article, :education]]
    )

    attribute(:title, :string, allow_nil?: false, public?: true)

    attribute(:risk, :atom,
      allow_nil?: false,
      public?: true,
      constraints: [one_of: [:low, :elevated]]
    )

    attribute(:author_id, :string, allow_nil?: false, public?: true)
    attribute(:en, {:array, :map}, allow_nil?: false, public?: true)
    attribute(:af, {:array, :map}, allow_nil?: false, public?: true)
    attribute(:en_id, :uuid, allow_nil?: false, public?: true)
    attribute(:af_id, :uuid, allow_nil?: false, public?: true)
    create_timestamp(:inserted_at, type: :utc_datetime_usec, public?: true)
  end
end
