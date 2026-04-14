# Plan 2: Frontend CRUD + UX Upgrade

## 1. Add Frontend CRUD Contract
- Extend `app/javascript/dashboard/modules/integrations/store/agenda.js` with:
  - `getEvent(calendarId, eventId)` → Fetch single event details.
  - `createEvent(calendarId, eventData)` → Create new event.
  - `updateEvent(calendarId, eventId, eventData)` → Update existing event.
  - `deleteEvent(calendarId, eventId)` → Delete event.
- Add optimistic CRUD actions/mutations in store:
  - Optimistic add to local state before API response (create).
  - Optimistic update to local state before API response (update).
  - Optimistic remove from local state before API response (delete).
  - Rollback on error with user-facing notification.

## 2. Add Edit/Delete/Create UI
- **EventDetailModal.vue** event actions:
  - Add "Edit" button → Open edit form modal.
  - Add "Delete" button → Show confirmation modal → Call delete action.
  - Pre-fill form with existing event data for edit flow.
- **Create/Edit Form Modal** in Agenda flow:
  - Title, description, start time, end time, attendees fields.
  - Timezone selector (default to account timezone).
  - Validation: title required, start < end, no conflicts (optional).
  - "Create" button calls `createEvent` (new) or `updateEvent` (edit).
  - "Cancel" button closes modal without changes.

## 3. Add Creation Entry Points
- **"New Event" button in CalendarHeader.vue:**
  - Opens create form modal with empty state.
  - Pre-fill with current date (today or selected date from view).
- **"Clear Filters" button in CalendarHeader.vue:**
  - Reset date range, search, calendar filters to default.
- **Quick-create from day/hour area:**
  - Click on day/hour slot in week/day view → Auto-open create modal.
  - Pre-fill start time from slot, end time +1 hour.
  - Focus on title input for quick entry.

## 4. Improve Current Week/Day Readability
- **Overlap lane algorithm in WeekView.vue:**
  - Calculate overlapping events and assign lane positions.
  - Render events in parallel columns (not stacked).
  - Adjust event card width based on lane count.
- **All-day strip:**
  - Dedicated row above hourly view for all-day events.
  - Render without time slot constraints.
- **DayView component:**
  - Replace fallback/single-day rendering.
  - Full day timeline (6 AM–6 PM or configurable).
  - Hover to show event details/actions.
  - Same lane algorithm as WeekView.
- **Update EventCard.vue positioning:**
  - Use lane offsets and width calculations from algorithm.
  - Render in correct column + row based on overlap.

## 5. Fill i18n/Accessibility Gaps
- **Add missing i18n keys** in `config/locales/agenda.json` and frontend `app/javascript/dashboard/i18n/agenda.json`:
  - `agenda.new_event` → "New Event"
  - `agenda.edit_event` → "Edit Event"
  - `agenda.delete_event` → "Delete Event"
  - `agenda.event_deleted` → "Event deleted successfully"
  - `agenda.event_created` → "Event created successfully"
  - `agenda.event_updated` → "Event updated successfully"
  - `agenda.event_title` → "Event Title"
  - `agenda.event_description` → "Description"
  - `agenda.event_start` → "Start Time"
  - `agenda.event_end` → "End Time"
  - `agenda.confirm_delete` → "Are you sure you want to delete this event?"
  - Attendee status strings: `attending`, `tentative`, `declined`, `no_response`
- **Add aria-labels and semantic HTML:**
  - Button labels for screen readers.
  - Form field labels (not just placeholders).
  - Event card announcement for attendee count/status.
  - Modal role + aria-labelledby for accessibility.

## 6. Verify
- **Lint:**
  - `pnpm eslint` passes for Vue components (EventDetailModal, CalendarHeader, WeekView, DayView, EventCard).
  - No console warnings.
- **Targeted component/store tests:**
  - Agenda store actions (create/update/delete) dispatch with correct payloads.
  - Optimistic updates and rollback on error.
  - EventDetailModal renders event data correctly.
  - WeekView renders overlapping events in correct lanes.
  - DayView renders full day timeline.
- **Manual flow:**
  - Create event from "New Event" button and quick-slot click.
  - Edit event from EventDetailModal.
  - Delete event with confirmation.
  - Verify overlap/all-day rendering on week and day views.
  - Test i18n strings appear correctly (check language switching if available).

