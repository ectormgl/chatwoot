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
    Current.account.google_calendar_credential&.destroy!
    head :ok
  end
end
