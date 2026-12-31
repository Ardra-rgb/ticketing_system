class User < ApplicationRecord
  has_secure_password
  
  attribute :is_active, :boolean, default: true
  has_many :comments, dependent: :nullify
  has_many :tickets, dependent: :nullify
  has_many :assigned_tickets, class_name: "Ticket",
                               foreign_key: "assignee_id",
                               dependent: :nullify

  has_many :sessions, dependent: :destroy

  alias_attribute :email_address, :email

  has_many :ticket_histories, dependent: :nullify

  validates :role, inclusion: { in: %w[admin regular] }

  validates :name, presence: true
  validates :email, presence: true,
                      uniqueness: { case_sensitive: false }
  validates :deletion_reason, length: { maximum: 1000 }, allow_nil: true

  def admin?
    role == "admin"
  end
end