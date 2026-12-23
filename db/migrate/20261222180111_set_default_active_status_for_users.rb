
class SetDefaultActiveStatusForUsers < ActiveRecord::Migration[8.1]
  def up
    # Make existing NULL accounts active
    User.where(is_active: nil).update_all(is_active: true)

    # Set database default for future accounts
    change_column_default :users, :is_active, true

    # Prevent NULL account statuses
    change_column_null :users, :is_active, false
  end

  def down
    change_column_null :users, :is_active, true
    change_column_default :users, :is_active, nil
  end
end
