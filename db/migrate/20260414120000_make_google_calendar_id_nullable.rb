class MakeGoogleCalendarIdNullable < ActiveRecord::Migration[7.0]
  def change
    change_column_null :google_calendar_credentials, :calendar_id, true
  end
end
