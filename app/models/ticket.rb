class Ticket < ApplicationRecord
  belongs_to :user
  belongs_to :assignee, class_name: "User", optional: true

  validates :title, presence: true
  validates :description, presence: true
  validates :priority, inclusion: {
    in: %w[Low Medium High]
  }
  validates :status, inclusion: {
    in: %w[Open In\ Progress Resolved Closed Rejected]
  }
end