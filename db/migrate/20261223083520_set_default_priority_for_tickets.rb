class SetDefaultPriorityForTickets < ActiveRecord::Migration[8.1]
  def change
    change_column_default :tickets, :priority, from: nil, to: "Low"
  end
end