defmodule Lab.Publishing.Event do
  use Ash.Resource,
    domain: Lab.Publishing,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "publishing_events"
    repo Lab.Repo
  end

  actions do
    defaults [:read]

    create :record do
      accept [:article_id, :version_id, :kind, :actor_id, :reason]
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if expr(
                     ^actor(:role) in [
                       :editor,
                       :reviewer_en,
                       :reviewer_af,
                       :approver,
                       :publisher,
                       :worker
                     ]
                   )
    end

    policy action_type(:create) do
      authorize_if actor_attribute_equals(:role, :publication_writer)
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :article_id, :uuid, allow_nil?: false, public?: true
    attribute :version_id, :uuid, allow_nil?: false, public?: true
    attribute :kind, :atom, allow_nil?: false, public?: true
    attribute :actor_id, :string, allow_nil?: false, public?: true
    attribute :reason, :string, public?: true
    create_timestamp :inserted_at
  end
end
