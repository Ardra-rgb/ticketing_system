class PreserveUserRecordsOnDeletion < ActiveRecord::Migration[8.1]
  def up
    # Keep historical rows valid while removing the account reference on deletion.
    change_column_null :tickets, :user_id, true
    change_column_null :comments, :user_id, true
    change_column_null :ticket_histories, :user_id, true

    remove_foreign_key :tickets, column: :user_id
    add_foreign_key :tickets, :users, column: :user_id, on_delete: :nullify

    remove_foreign_key :tickets, column: :assignee_id
    add_foreign_key :tickets, :users, column: :assignee_id, on_delete: :nullify

    remove_foreign_key :comments, :users
    add_foreign_key :comments, :users, on_delete: :nullify

    remove_foreign_key :ticket_histories, :users
    add_foreign_key :ticket_histories, :users, on_delete: :nullify
  end

  def down
    nullable_records = %w[tickets comments ticket_histories].any? do |table|
      connection.select_value("SELECT 1 FROM #{table} WHERE user_id IS NULL LIMIT 1")
    end
    if nullable_records
      raise ActiveRecord::IrreversibleMigration,
            "Cannot restore required user references after deleted-user records have been retained."
    end

    remove_foreign_key :tickets, column: :user_id
    add_foreign_key :tickets, :users, column: :user_id

    remove_foreign_key :tickets, column: :assignee_id
    add_foreign_key :tickets, :users, column: :assignee_id

    remove_foreign_key :comments, :users
    add_foreign_key :comments, :users

    remove_foreign_key :ticket_histories, :users
    add_foreign_key :ticket_histories, :users

    change_column_null :tickets, :user_id, false
    change_column_null :comments, :user_id, false
    change_column_null :ticket_histories, :user_id, false
  end
end
