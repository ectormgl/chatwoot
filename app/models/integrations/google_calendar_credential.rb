# == Schema Information
#
# Table name: google_calendar_credentials
#
#  id               :bigint           not null, primary key
#  access_token     :text
#  email            :string
#  refresh_token    :text
#  settings         :jsonb
#  token_expires_at :datetime
#  created_at       :datetime         not null
#  updated_at       :datetime         not null
#  account_id       :bigint           not null
#  calendar_id      :string
#
# Indexes
#
#  index_google_calendar_credentials_on_account_id  (account_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (account_id => accounts.id)
#
class Integrations::GoogleCalendarCredential < ApplicationRecord
  self.table_name = 'google_calendar_credentials'

  belongs_to :account

  if Chatwoot.encryption_configured?
    encrypts :access_token
    encrypts :refresh_token
  end

  validates :account_id, uniqueness: true

  def token_expired?
    token_expires_at.present? && token_expires_at < Time.current
  end

  def credentials_configured?
    access_token.present? && refresh_token.present?
  end

  def fully_provisioned?
    credentials_configured? && calendar_id.present?
  end
end
