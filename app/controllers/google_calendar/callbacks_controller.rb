class GoogleCalendar::CallbacksController < ApplicationController
  include GoogleConcern

  def show
    @response = google_client.auth_code.get_token(
      params[:code],
      redirect_uri: "#{base_url}/google_calendar/callback"
    )

    persist_credential!
    bootstrap_calendar!
    redirect_to success_redirect_uri
  rescue StandardError => e
    ChatwootExceptionTracker.new(e).capture_exception
    redirect_to failure_redirect_uri
  end

  private

  def persist_credential!
    cred = Integrations::GoogleCalendarCredential.find_or_initialize_by(account_id: account.id)
    cred.assign_attributes(
      access_token: parsed_body['access_token'],
      refresh_token: parsed_body['refresh_token'] || cred.refresh_token,
      token_expires_at: Time.current + parsed_body['expires_in'].to_i.seconds,
      email: extract_email
    )
    cred.save!
    @credential = cred
    Rails.logger.info(
      "[GoogleCalendar] credential persisted account_id=#{account.id} " \
      "refresh_token_present=#{cred.refresh_token.present?} " \
      "expires_at=#{cred.token_expires_at&.iso8601}"
    )
  end

  def bootstrap_calendar!
    Integrations::GoogleCalendarService.new(account).bootstrap_app_calendar!
  end

  def extract_email
    return nil if parsed_body['id_token'].blank?

    decoded = JWT.decode(parsed_body['id_token'], nil, false)
    decoded[0]['email']
  rescue StandardError
    nil
  end

  def parsed_body
    @parsed_body ||= @response.response.parsed
  end

  def account
    @account ||= begin
      raise ActionController::BadRequest, 'Missing state variable' if params[:state].blank?

      acc = GlobalID::Locator.locate_signed(params[:state])
      raise 'Invalid or expired state' if acc.nil?

      acc
    end
  end

  def base_url
    ENV.fetch('FRONTEND_URL', 'http://localhost:3000')
  end

  def success_redirect_uri
    "#{base_url}/app/accounts/#{account.id}/settings/integrations/google_calendar"
  end

  def failure_redirect_uri
    "#{base_url}/app/accounts/#{account.id}/settings/integrations/google_calendar?error=oauth_failed"
  end
end
