class CreateTicketHistories < ActiveRecord::Migration[8.1]
  def change
    create_table :ticket_histories do |t|
      t.references :ticket, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.string :event_type
      t.string :old_value
      t.string :new_value

      t.timestamps
    end
  end
end
