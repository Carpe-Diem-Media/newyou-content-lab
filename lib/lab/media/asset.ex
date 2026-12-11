defmodule Lab.Media.Asset do
  use Ash.Resource,
    otp_app: :lab,
    domain: Lab.Media,
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "media_assets"
    repo Lab.Repo
  end

  actions do
    defaults [:read]

    create :stage do
      accept [
        :kind,
        :id,
        :family_id,
        :parent_id,
        :bytes,
        :checksum,
        :alt_en,
        :alt_af,
        :rights,
        :status
      ]
    end

    update :withdraw do
      accept []
      change set_attribute(:status, :withdrawn)
    end

    update :interrupt do
      accept []
      change set_attribute(:status, :failed)
      change set_attribute(:bytes, nil)
    end

    update :recover do
      accept [:bytes]
      change set_attribute(:status, :usable)
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if actor_attribute_equals(:role, :editor)
      authorize_if actor_attribute_equals(:role, :reviewer_en)
      authorize_if actor_attribute_equals(:role, :reviewer_af)
      authorize_if actor_attribute_equals(:role, :approver)
      authorize_if actor_attribute_equals(:role, :publisher)
      authorize_if actor_attribute_equals(:role, :worker)
    end

    policy action_type([:create, :update]) do
      authorize_if actor_attribute_equals(:role, :media_writer)
    end
  end

  attributes do
    uuid_primary_key :id, writable?: true
    attribute :family_id, :uuid, allow_nil?: false, public?: true
    attribute :parent_id, :uuid, public?: true
    attribute :kind, :atom, allow_nil?: false
    attribute :bytes, :binary, allow_nil?: true, sensitive?: true
    attribute :checksum, :string, allow_nil?: false, public?: true
    attribute :alt_en, :string, allow_nil?: false, public?: true
    attribute :alt_af, :string, allow_nil?: false, public?: true
    attribute :rights, :string, allow_nil?: false, public?: true

    attribute :status, :atom,
      constraints: [one_of: [:usable, :failed, :withdrawn]],
      allow_nil?: false,
      public?: true

    create_timestamp :inserted_at
  end
end
