class AddRejectionReasonToTickets < ActiveRecord::Migration[8.1]
  def change
    add_column :tickets, :rejection_reason, :text
  end
end
