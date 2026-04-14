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

  def show
    return render json: { error: 'invalid event id' }, status: :bad_request unless valid_event_id?(params[:id])

    with_service { |svc| render_event_result(svc.fetch_event(params[:id])) }
  end

  def create
    attrs, error = build_event_attrs(create: true)
    return render json: { error: error }, status: :unprocessable_entity if error

    with_service { |svc| render_event_result(svc.create_event(attrs), status: :created) }
  end

  def update
    return render json: { error: 'invalid event id' }, status: :bad_request unless valid_event_id?(params[:id])

    attrs, error = build_event_attrs(create: false)
    return render json: { error: error }, status: :unprocessable_entity if error

    with_service { |svc| render_event_result(svc.update_event(params[:id], attrs)) }
  end

  def destroy
    return render json: { error: 'invalid event id' }, status: :bad_request unless valid_event_id?(params[:id])

    with_service do |svc|
      result = svc.delete_event(params[:id])
      if result[:error]
        render json: { error: result[:error] }, status: http_status_for(result[:error_code])
      else
        head :no_content
      end
    end
  end

  private

  def with_service
    service = Integrations::GoogleCalendarService.new(Current.account)
    unless service.configured?
      return render json: { configured: false, error: 'Google Calendar not configured' }, status: :unprocessable_entity
    end

    yield service
  end

  def render_event_result(result, status: :ok)
    if result[:error]
      render json: { error: result[:error] }, status: http_status_for(result[:error_code])
    else
      render json: { event: result[:event] }, status: status
    end
  end

  def http_status_for(code)
    {
      not_configured: :unprocessable_entity,
      reauth_required: :unauthorized,
      unauthorized: :unauthorized,
      not_found: :not_found,
      rate_limited: :too_many_requests,
      client_error: :bad_request,
      server_error: :bad_gateway
    }[code] || :internal_server_error
  end

  def event_params
    params.permit(:title, :description, :location, :start_time, :end_time, :all_day, :professional, :service)
  end

  def build_event_attrs(create:)
    attrs = event_params.to_h.symbolize_keys
    attrs[:all_day] = ActiveModel::Type::Boolean.new.cast(attrs[:all_day]) if attrs.key?(:all_day)

    if create
      return [nil, 'title is required'] if attrs[:title].blank?
      return [nil, 'start_time is required'] if attrs[:start_time].blank?
      return [nil, 'end_time is required'] if attrs[:end_time].blank?
    end

    if attrs[:start_time] && attrs[:end_time] && !attrs[:all_day]
      begin
        start_t = Time.zone.parse(attrs[:start_time].to_s)
        end_t = Time.zone.parse(attrs[:end_time].to_s)
        return [nil, 'end_time must be after start_time'] if end_t <= start_t
      rescue ArgumentError, TypeError
        return [nil, 'invalid start_time or end_time']
      end
    end

    [attrs, nil]
  end


  # Google Calendar event IDs are base32hex-encoded, up to 1024 chars per API docs.
  # Reject anything that can't possibly be a valid ID before it reaches the SDK.
  def valid_event_id?(id)
    id.present? && id.match?(/\A[a-v0-9_]{1,1024}\z/i)
  end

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
