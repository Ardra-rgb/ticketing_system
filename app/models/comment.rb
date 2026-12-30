class Comment < ApplicationRecord
  belongs_to :ticket
  belongs_to :user, optional: true

  validates :content, presence: true
end
