module Integrations
  class GoogleCalendarService
    class ReauthRequiredError < StandardError; end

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
    rescue ReauthRequiredError => e
      log_error(:reauth_required, e)
      { error: 'Reauthentication required. Please reconnect Google Calendar.', error_code: :reauth_required, events: [] }
    rescue Google::Apis::AuthorizationError => e
      # Clear stored tokens so subsequent calls immediately return configured? == false
      # instead of retrying with a known-bad access token.
      @credential.update!(access_token: nil, refresh_token: nil, token_expires_at: nil)
      log_error(:reauth_required, e)
      { error: 'Reauthentication required. Please reconnect Google Calendar.', error_code: :reauth_required, events: [] }
    rescue Google::Apis::ClientError => e
      # A 404 here means the calendar_id itself is stale (deleted or from a different OAuth
      # client). Recover once: re-bootstrap to find or create the correct calendar, then retry.
      if e.status_code == 404 && !@stale_calendar_recovered
        Rails.logger.warn(
          "[GoogleCalendar] calendar_id not found during list_events, re-bootstrapping " \
          "account_id=#{@account.id} calendar_id=#{@credential.calendar_id}"
        )
        @credential.update!(calendar_id: nil)
        @stale_calendar_recovered = true
        new_id = bootstrap_app_calendar!
        return fetch_events(start_date: start_date, end_date: end_date) if new_id.present?
      end
      { error: e.message, events: [] }
    end

    def bootstrap_app_calendar!(summary: 'Chatwoot Agenda', time_zone: 'America/Sao_Paulo')
      load_google_sdk!
      @calendar ||= Google::Apis::CalendarV3::CalendarService.new
      refresh_token_if_needed!
      authorize_client!

      # Optimistic short-circuit: if the stored id looks valid, verify it's still accessible
      # before trusting it. A stale id (deleted calendar or different OAuth client) returns 404.
      if @credential.calendar_id.to_s.include?('@group.calendar.google.com')
        begin
          @calendar.get_calendar(@credential.calendar_id)
          return @credential.calendar_id
        rescue Google::Apis::ClientError => e
          Rails.logger.warn(
            "[GoogleCalendar] stored calendar_id no longer accessible (#{e.status_code}), " \
            "re-discovering account_id=#{@account.id}"
          )
          @credential.update!(calendar_id: nil)
        end
      end

      # Scenario B recovery: calendar_id lost from DB but calendar still exists on Google.
      # calendar.app.created binds calendars to our OAuth client — same app + same Google
      # account always sees its app-created calendars regardless of gap.
      if (existing_id = find_existing_app_calendar(summary))
        @credential.update!(calendar_id: existing_id)
        return existing_id
      end

      new_cal = Google::Apis::CalendarV3::Calendar.new(summary: summary, time_zone: time_zone)
      created = @calendar.insert_calendar(new_cal)
      @credential.update!(calendar_id: created.id)
      created.id
    end

    def create_event(attrs)
      with_calendar do
        event = build_event(Google::Apis::CalendarV3::Event.new, attrs)
        result = @calendar.insert_event(@credential.calendar_id, event)
        { event: format_event(result), error: nil }
      end
    end

    def update_event(event_id, attrs)
      with_calendar do
        # GET + PUT (full replace). If the event was modified externally between these
        # two calls the intermediate change is lost. Acceptable for MVP; use patch_event
        # with ETag if conflict-safety becomes a requirement.
        existing = @calendar.get_event(@credential.calendar_id, event_id)
        event = build_event(existing, attrs)
        result = @calendar.update_event(@credential.calendar_id, event_id, event)
        { event: format_event(result), error: nil }
      end
    end

    def delete_event(event_id)
      with_calendar do
        @calendar.delete_event(@credential.calendar_id, event_id)
        { event: nil, error: nil }
      end
    end

    def fetch_event(event_id)
      with_calendar do
        result = @calendar.get_event(@credential.calendar_id, event_id)
        { event: format_event(result), error: nil }
      end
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
      raise ReauthRequiredError, 'Missing refresh token' if @credential.refresh_token.blank?

      old_expiry = @credential.token_expires_at
      started_at = Time.current

      auth = Google::Auth::UserRefreshCredentials.new(
        client_id: ENV.fetch('GOOGLE_OAUTH_CLIENT_ID', nil),
        client_secret: ENV.fetch('GOOGLE_OAUTH_CLIENT_SECRET', nil),
        refresh_token: @credential.refresh_token
      )

      auth.fetch_access_token!

      new_expiry = Time.current + auth.expires_in.seconds
      @credential.update!(access_token: auth.access_token, token_expires_at: new_expiry)

      Rails.logger.info(
        "[GoogleCalendar] token refreshed account_id=#{@account.id} " \
        "old_expiry=#{old_expiry&.iso8601} new_expiry=#{new_expiry.iso8601} " \
        "latency_ms=#{((Time.current - started_at) * 1000).round}"
      )
    rescue Signet::AuthorizationError, Google::Apis::AuthorizationError => e
      Rails.logger.error("[GoogleCalendar] refresh failed account_id=#{@account.id}: #{e.message}")
      @credential.update!(access_token: nil, refresh_token: nil, token_expires_at: nil)
      raise ReauthRequiredError, 'Refresh token revoked or expired'
    end

    def find_existing_app_calendar(summary)
      list = @calendar.list_calendar_lists
      entry = list.items&.find { |i| i.summary == summary }
      entry&.id
    rescue Google::Apis::Error => e
      Rails.logger.warn("[GoogleCalendar] list_calendar_lists failed: #{e.message}")
      nil
    end

    def with_calendar
      return { event: nil, error: 'Google Calendar not configured', error_code: :not_configured } unless configured?
      return { event: nil, error: 'App calendar not provisioned. Reconnect Google Calendar.', error_code: :not_configured } if @credential.calendar_id.blank?

      load_google_sdk!
      @calendar ||= Google::Apis::CalendarV3::CalendarService.new
      refresh_token_if_needed!
      authorize_client!

      yield
    rescue ReauthRequiredError => e
      log_error(:reauth_required, e)
      { event: nil, error: 'Reauthentication required. Please reconnect Google Calendar.', error_code: :reauth_required }
    rescue Google::Apis::AuthorizationError => e
      log_error(:unauthorized, e)
      { event: nil, error: 'Authorization error', error_code: :unauthorized }
    rescue Google::Apis::RateLimitError => e
      log_error(:rate_limited, e)
      { event: nil, error: 'Google API rate limit', error_code: :rate_limited }
    rescue Google::Apis::ClientError => e
      code = e.status_code == 404 ? :not_found : :client_error
      log_error(code, e)
      { event: nil, error: e.message, error_code: code }
    rescue Google::Apis::ServerError => e
      log_error(:server_error, e)
      { event: nil, error: 'Google API error', error_code: :server_error }
    end

    def log_error(code, error)
      Rails.logger.error(
        "[GoogleCalendar] error account_id=#{@account.id} calendar_id=#{@credential&.calendar_id} " \
        "code=#{code} message=#{error.message}"
      )
    end

    def build_event(event, attrs)
      event.summary = attrs[:title] if attrs.key?(:title)
      event.description = attrs[:description] if attrs.key?(:description)
      event.location = attrs[:location] if attrs.key?(:location)

      if attrs.key?(:start_time) || attrs.key?(:end_time) || attrs.key?(:all_day)
        all_day = attrs[:all_day]
        event.start = build_event_time(attrs[:start_time], all_day) if attrs[:start_time]
        event.end = build_event_time(attrs[:end_time], all_day) if attrs[:end_time]
      end

      if attrs.key?(:professional) || attrs.key?(:service)
        props = event.extended_properties || Google::Apis::CalendarV3::Event::ExtendedProperties.new
        private_props = props.private_properties || {}
        # Use key? so callers can explicitly clear a field by passing nil/empty string.
        private_props['professional'] = attrs[:professional].to_s if attrs.key?(:professional)
        private_props['service'] = attrs[:service].to_s if attrs.key?(:service)
        props.private_properties = private_props
        event.extended_properties = props
      end

      event
    end

    def build_event_time(value, all_day)
      edt = Google::Apis::CalendarV3::EventDateTime.new
      if all_day
        edt.date = value.is_a?(Date) ? value.to_s : Date.parse(value.to_s).to_s
      else
        edt.date_time = value.is_a?(Time) ? value.iso8601 : Time.zone.parse(value.to_s).iso8601
      end
      edt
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
        # background_color is the calendar's default color (hex, e.g. "#a4bdfc").
        # Only used by the frontend when color_id is nil (event inherits calendar color).
        background_color: calendar_background_color,
        professional: extract_professional(event),
        service: extract_service(event)
      }
    end

    # Fetches and memoizes the calendar's background color hex (e.g. "#a4bdfc").
    # Returns nil on error — non-fatal, frontend falls back to brand color.
    def calendar_background_color
      return @calendar_bg_color if defined?(@calendar_bg_color)

      @calendar_bg_color = begin
        entry = @calendar.get_calendar_list(@credential.calendar_id)
        entry.background_color
      rescue Google::Apis::Error => e
        Rails.logger.warn("[GoogleCalendar] could not fetch calendar color: #{e.message}")
        nil
      end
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
