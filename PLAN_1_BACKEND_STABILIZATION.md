# Plan 1: Backend Stabilization (Current Scopes Only)

## 1. Lock Scope Boundary
- Keep `calendar.app.created` + `calendar.calendarlist.readonly` unchanged in `authorizations_controller.rb`.
- Keep all write/read actions pinned to credential `calendar_id` (app-created calendar only).
- Keep `/.../auth/calendar.app.created` endpoint intact.
- **No expansion to personal calendars or other scopes.**

## 2. Add Service CRUD Under Same Scope
- Extend `google_calendar_service.rb` with:
  - `create_event(calendar_id, event_data)` → Post event to Google Calendar API
  - `update_event(calendar_id, event_id, event_data)` → Update event on Google Calendar API
  - `delete_event(calendar_id, event_id)` → Delete event from Google Calendar API
  - `fetch_event(calendar_id, event_id)` → Fetch single event details
- Reuse existing token refresh and authorization path (no new auth flows).
- Add structured error handling (auth, validation, not found, transient Google errors).

## 3. Add Account-Scoped Event Endpoints
- Implement CRUD actions in `google_calendar_controller.rb`:
  - `POST /accounts/:account_id/integrations/calendar/events` (create)
  - `PATCH /accounts/:account_id/integrations/calendar/events/:event_id` (update)
  - `DELETE /accounts/:account_id/integrations/calendar/events/:event_id` (delete)
  - `GET /accounts/:account_id/integrations/calendar/events/:event_id` (fetch)
- Keep list endpoint behavior unchanged in `agenda_controller.rb` (readonly, already public).

## 4. Permission Alignment (Admins + Agents)
- Extend policy path in `agenda_policy.rb` (or split into event_policy.rb):
  - Admins can CRUD events on account calendar.
  - Agents can CRUD events on account calendar (if permitted via role).
  - Non-members blocked from all CRUD.
- Use credentials to check scope authorization (calendar.app.created acts as gate).

## 5. Route Updates
- Add event CRUD routes in `config/routes.rb` under account integration namespace:
  ```ruby
  namespace :accounts do
    resources :calendar_events, only: [:create, :update, :destroy, :show]
  end
  ```
- Ensure routes align with controller namespacing.

## 6. Hardening
- **Structured error responses:**
  - 401 Unauthorized (missing/expired credentials)
  - 403 Forbidden (insufficient permission/scope)
  - 404 Not Found (event/calendar not found on Google)
  - 400 Bad Request (invalid event data)
  - 429 Too Many Requests (Google API rate limit)
  - 500 Internal Server Error (transient Google API outage)
- **Better logs** with account ID, calendar ID, event ID context.
- Validate event payload before sending to Google (title, start time, end time, etc.).
- Add request ID tracking for Google API debugging.

## 7. Verify
- **Service specs** (`spec/services/google_calendar_service_spec.rb`):
  - Mock Google API responses for create/update/delete/fetch.
  - Test error handling (auth, validation, not found).
  - Test token refresh on 401/403.
- **Request specs** (`spec/requests/google_calendar_controller_spec.rb`):
  - Admin can CRUD events.
  - Agent can CRUD events (if role allows).
  - Non-member blocked.
  - Proper error responses returned.
- **Manual API flow:**
  - Create event → verify on Google Calendar.
  - Update event → verify on Google Calendar.
  - List events → verify latest state.
  - Delete event → verify removed from Google Calendar.

