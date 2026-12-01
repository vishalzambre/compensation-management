class AuditLog < ApplicationRecord
  belongs_to :actor, class_name: "User", optional: true
  belongs_to :employee, optional: true

  # Writes an audit row in the caller's transaction.
  #
  # @param actor [User, nil] HR manager who made the change. Nil only for seed data.
  # @param action [String] dot-separated event name such as "compensation.revised"
  # @param record [ApplicationRecord] persisted row the event refers to
  # @param employee [Employee, nil] person the event is about, when there is one
  # @param changeset [Hash] field names mapped to [before, after] pairs
  # @return [AuditLog]
  def self.record!(actor:, action:, record:, employee: nil, changeset:)
    create!(
      actor: actor,
      action: action,
      record_type: record.class.name,
      record_id: record.id,
      employee: employee,
      changeset: changeset,
      created_at: Time.current
    )
  end
end
