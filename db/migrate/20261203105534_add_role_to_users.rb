class AddRoleToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :role, :string, default: "regular", null: false

    add_reference :tickets, :assignee,
                  foreign_key: { to_table: :users }
  end
end
