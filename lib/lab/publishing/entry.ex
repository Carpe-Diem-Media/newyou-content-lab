defmodule Lab.Publishing.Entry do
  use Ash.Resource,
    domain: Lab.Publishing,
    extensions: [AshStateMachine],
    data_layer: AshPostgres.DataLayer,
    authorizers: [Ash.Policy.Authorizer]

  postgres do
    table "publishing_entries"
    repo Lab.Repo
  end

  state_machine do
    initial_states [:submitted]
    default_initial_state :submitted

    transitions do
      transition :review,
        from: :submitted,
        to: [:submitted, :approved, :rejected, :changes_requested]

      transition :schedule, from: [:approved, :scheduled], to: :scheduled
      transition :cancel, from: :scheduled, to: :approved

      transition :activate,
        from: [:approved, :scheduled, :failed],
        to: [:published, :failed, :stale]

      transition :retire, from: :published, to: [:superseded, :withdrawn]
    end
  end

  actions do
    defaults [:read]

    create :open_review do
      accept [:version_id, :article_id]
    end

    for command <- [:review, :schedule, :cancel, :activate, :retire] do
      update command do
        accept [:approvals, :due_at, :reason, :correction_reason]
        require_atomic? false
        argument :target, :atom, allow_nil?: false

        change fn cs, _ ->
          AshStateMachine.transition_state(cs, Ash.Changeset.get_argument(cs, :target))
        end
      end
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

      authorize_if actor_attribute_equals(:role, :publication_writer)
    end

    policy action_type([:create, :update]) do
      authorize_if actor_attribute_equals(:role, :publication_writer)
    end
  end

  attributes do
    uuid_primary_key :id
    attribute :version_id, :uuid, allow_nil?: false, public?: true
    attribute :article_id, :uuid, allow_nil?: false, public?: true

    attribute :approvals, {:array, :string}, allow_nil?: false, default: [], public?: true
    attribute :due_at, :utc_datetime_usec, public?: true
    attribute :reason, :string, public?: true
    attribute :correction_reason, :string
    create_timestamp :inserted_at
    update_timestamp :updated_at
  end

  identities do
    identity :one_version, [:version_id]
  end
end
