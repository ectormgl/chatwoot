class Api::V1::Accounts::AgendaController < Api::V1::Accounts::BaseController
  before_action :check_agenda_authorization

  def index
    service = Integrations::GoogleCalendarService.new(Current.account)

    unless service.configured?
      return render json: {
        configured: false,
        error: 'Google Calendar not configured',
        events: []
      }, status: :ok
    end

    date = parse_date(params[:date])
    view_type = params[:view] || 'week'

    result = case view_type
             when 'day'
               service.fetch_events_for_day(date)
             when 'month'
               service.fetch_events_for_month(date)
             else
               service.fetch_events_for_week(date)
             end

    all_events = result[:events] || []
    events = apply_filters(all_events)

    render json: {
      configured: true,
      events: events,
      filters: {
        professionals: extract_unique_professionals(all_events),
        services: extract_unique_services(all_events)
      },
      error: result[:error]
    }
  end

  def integration_config
    credential = Current.account.google_calendar_credential

    render json: {
      configured: credential&.credentials_configured? || false,
      email: credential&.email,
      calendar_id: credential&.calendar_id
    }
  end

  private

  def check_agenda_authorization
    raise Pundit::NotAuthorizedError unless Current.account_user
  end

  def parse_date(date_param)
    Date.parse(date_param)
  rescue StandardError
    Date.current
  end

  def apply_filters(events)
    events = filter_by_professional(events, params[:professional]) if params[:professional].present?
    events = filter_by_service(events, params[:service]) if params[:service].present?
    events
  end

  def filter_by_professional(events, professional)
    events.select { |e| e[:professional]&.downcase&.include?(professional.downcase) }
  end

  def filter_by_service(events, service)
    events.select { |e| e[:service]&.downcase&.include?(service.downcase) }
  end

  def extract_unique_professionals(events)
    events.filter_map { |e| e[:professional] }.uniq.sort
  end

  def extract_unique_services(events)
    events.filter_map { |e| e[:service] }.uniq.sort
  end
end
