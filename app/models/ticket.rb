
class Ticket < ApplicationRecord
  belongs_to :user, optional: true
  belongs_to :assignee, class_name: "User", optional: true

  has_many :ticket_histories, dependent: :destroy

  validates :title, presence: true
  validates :description, presence: true
  has_many :comments, dependent: :destroy

 validates :priority, inclusion: {
  in: %w[Low Medium High]
 }, allow_nil: true

  validates :status, inclusion: {
    in: %w[Open In\ Progress Resolved Closed Rejected]
  }

  # Define the permitted status transitions
  STATUS_TRANSITIONS = {
  "Open" => ["In Progress", "Closed", "Rejected"],
  "In Progress" => ["Resolved", "Closed", "Rejected", "Open"],
  "Resolved" => ["Closed"],
  "Closed" => [],
  "Rejected" => []
}.freeze

  validate :status_transition_must_be_valid,
           if: -> { will_save_change_to_status? && !new_record? }



  private

  def status_transition_must_be_valid
    old_status, new_status = status_change_to_be_saved

    allowed_statuses = STATUS_TRANSITIONS[old_status] || []

    unless allowed_statuses.include?(new_status)
      errors.add(:status, "cannot be changed from #{old_status} to #{new_status}")
    end
  end
end
