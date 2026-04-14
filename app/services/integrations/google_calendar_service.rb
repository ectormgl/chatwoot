module Integrations
  class GoogleCalendarService
    def initialize(account)
      @account = account
      @credential = account.google_calendar_credential
    end

    def configured?
      @credential&.credentials_configured?
    end

    def fetch_events(start_date:, end_date:, calendar_id: nil)
      return { error: 'Google Calendar not configured', events: [] } unless configured?
      return { error: 'App calendar not provisioned. Reconnect Google Calendar.', events: [] } if @credential.calendar_id.blank?

      load_google_sdk!
      @calendar ||= Google::Apis::CalendarV3::CalendarService.new
      refresh_token_if_needed!
      authorize_client!

      # Scope `calendar.app.created` only allows the app to read/write its own calendar.
      # Ignore any caller-supplied id and pin to the bootstrapped one.
      calendar_id = @credential.calendar_id

      events = @calendar.list_events(
        calendar_id,
        time_min: start_date.beginning_of_day.iso8601,
        time_max: end_date.end_of_day.iso8601,
        single_events: true,
        order_by: 'startTime',
        max_results: 500
      )

      format_events(events.items)
    rescue Google::Apis::AuthorizationError => e
      handle_auth_error(e)
    rescue Google::Apis::ClientError => e
      { error: e.message, events: [] }
    end

    def bootstrap_app_calendar!(summary: 'Chatwoot Agenda', time_zone: 'America/Sao_Paulo')
      # Idempotent: skip if we already own a real Google calendar id.
      return @credential.calendar_id if @credential.calendar_id.to_s.include?('@group.calendar.google.com')

      load_google_sdk!
      @calendar ||= Google::Apis::CalendarV3::CalendarService.new
      refresh_token_if_needed!
      authorize_client!

      new_cal = Google::Apis::CalendarV3::Calendar.new(summary: summary, time_zone: time_zone)
      created = @calendar.insert_calendar(new_cal)
      @credential.update!(calendar_id: created.id)
      created.id
    end

    def fetch_events_for_day(date)
      fetch_events(start_date: date, end_date: date)
    end

    def fetch_events_for_week(date)
      fetch_events(start_date: date.beginning_of_week, end_date: date.end_of_week)
    end

    def fetch_events_for_month(date)
      fetch_events(start_date: date.beginning_of_month, end_date: date.end_of_month)
    end

    private

    def load_google_sdk!
      return if defined?(@google_sdk_loaded)

      require 'google/apis/calendar_v3'
      require 'googleauth'
      @google_sdk_loaded = true
    end

    def authorize_client!
      @calendar.authorization = Google::Auth::UserRefreshCredentials.new(
        client_id: ENV.fetch('GOOGLE_OAUTH_CLIENT_ID', nil),
        client_secret: ENV.fetch('GOOGLE_OAUTH_CLIENT_SECRET', nil),
        refresh_token: @credential.refresh_token,
        access_token: @credential.access_token,
        expires_at: @credential.token_expires_at
      )
    end

    def refresh_token_if_needed!
      return unless @credential.token_expired?

      auth = Google::Auth::UserRefreshCredentials.new(
        client_id: ENV.fetch('GOOGLE_OAUTH_CLIENT_ID', nil),
        client_secret: ENV.fetch('GOOGLE_OAUTH_CLIENT_SECRET', nil),
        refresh_token: @credential.refresh_token
      )

      auth.fetch_access_token!

      @credential.update!(
        access_token: auth.access_token,
        token_expires_at: Time.current + auth.expires_in.seconds
      )
    end

    def format_events(items)
      {
        events: items.map { |event| format_event(event) },
        error: nil
      }
    end

    def format_event(event)
      {
        id: event.id,
        title: event.summary || '(Sem título)',
        description: event.description,
        location: event.location,
        start_time: parse_event_time(event.start),
        end_time: parse_event_time(event.end),
        all_day: event.start&.date.present?,
        status: event.status,
        attendees: format_attendees(event.attendees),
        organizer: event.organizer&.email,
        html_link: event.html_link,
        color_id: event.color_id,
        professional: extract_professional(event),
        service: extract_service(event)
      }
    end

    def parse_event_time(time_obj)
      return nil unless time_obj

      time_obj.date_time&.iso8601 || time_obj.date
    end

    def format_attendees(attendees)
      return [] unless attendees

      attendees.map do |a|
        { email: a.email, name: a.display_name, status: a.response_status }
      end
    end

    def extract_professional(event)
      return $1 if event.summary&.match(/\[([^\]]+)\]/)

      event.extended_properties&.private_properties&.dig('professional')
    end

    def extract_service(event)
      event.extended_properties&.private_properties&.dig('service')
    end

    def handle_auth_error(error)
      Rails.logger.error("Google Calendar Auth Error: #{error.message}")
      { error: 'Authentication failed. Please reconnect Google Calendar.', events: [] }
    end
  end
end
