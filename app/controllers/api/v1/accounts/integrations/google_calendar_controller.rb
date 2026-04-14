class Api::V1::Accounts::Integrations::GoogleCalendarController < Api::V1::Accounts::BaseController
  before_action :check_admin_authorization?

  def show
    cred = Current.account.google_calendar_credential
    render json: {
      enabled: cred&.fully_provisioned? || false,
      email: cred&.email,
      calendar_id: cred&.calendar_id
    }
  end

  def destroy
    cred = Current.account.google_calendar_credential
    return head :ok if cred.blank?

    revoke_refresh_token(cred.refresh_token)
    cred.update!(access_token: nil, refresh_token: nil, token_expires_at: nil)
    head :ok
  end

  private

  def revoke_refresh_token(token)
    return if token.blank?

    require 'net/http'
    uri = URI('https://oauth2.googleapis.com/revoke')
    Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                                        verify_mode: OpenSSL::SSL::VERIFY_PEER,
                                        open_timeout: 3,
                                        read_timeout: 3) do |http|
      http.post(uri.path, URI.encode_www_form(token: token))
    end
  rescue StandardError => e
    Rails.logger.warn("[GoogleCalendar] refresh token revoke failed: #{e.message}")
  end
end
