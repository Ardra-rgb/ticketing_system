class User < ApplicationRecord
  has_secure_password

  has_many :tickets, dependent: :destroy
  has_many :assigned_tickets, class_name: "Ticket",
                               foreign_key: "assignee_id"

  has_many :sessions, dependent: :destroy

  alias_attribute :email_address, :email

  has_many :ticket_histories, dependent: :destroy

  def admin?
    role == "admin"
  end
end