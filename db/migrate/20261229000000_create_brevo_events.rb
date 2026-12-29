# frozen_string_literal: true

class CreateBrevoEvents < ActiveRecord::Migration[8.0]
  def change
    create_table :brevo_events do |t|
      t.string :event, null: false, limit: 50
      t.string :email, null: false, limit: 513
      t.string :message_id, null: false, default: "", limit: 1000
      t.integer :user_id
      t.string :subject, limit: 500
      t.string :reason, limit: 1000
      t.datetime :occurred_at, null: false
      t.datetime :created_at, null: false
    end

    # Brevo sends an event again when it gets no answer, so this keeps each one once.
    add_index :brevo_events, %i[message_id event email occurred_at], unique: true
    add_index :brevo_events, :occurred_at
    add_index :brevo_events, :user_id
  end
end
