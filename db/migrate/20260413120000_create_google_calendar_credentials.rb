class CreateGoogleCalendarCredentials < ActiveRecord::Migration[7.0]
  def change
    create_table :google_calendar_credentials do |t|
      t.references :account, null: false, foreign_key: true, index: { unique: true }
      t.string :calendar_id, null: false
      t.text :access_token
      t.text :refresh_token
      t.datetime :token_expires_at
      t.string :email
      t.jsonb :settings, default: {}

      t.timestamps
    end
  end
end
