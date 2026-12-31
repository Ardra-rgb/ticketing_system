class AddDeletionReasonToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :deletion_reason, :text
  end
end
