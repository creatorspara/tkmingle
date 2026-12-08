# v3.0 Circle Events & Club Head Management Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Enhance Campus Circles in TKMingle v3.0 by allowing approved Club Heads (with campus admin approval) to log campus club events, generate shareable event codes, enable students to join events via code, and automatically schedule multi-tier smart reminders (1 day before, 30 mins before, and 15 mins/custom before event start).

**Architecture:** 
- **Backend (Supabase / PostgreSQL):** Schema additions for `circle_events`, `circle_event_attendees`, and `circle_head_requests`. Dedicated RPCs handle code verification, attendance registration, and admin role promotions with strict RLS policies.
- **Client (Flutter / Riverpod):** Extended Circle models and a new `CircleEventsRepository` managing event feeds, code verification, and event creation. 
- **Notification Engine (Local Notifications & Alarm Manager):** A dedicated `EventAlarmService` using `flutter_local_notifications` (`zonedSchedule`) and `timezone` to set exact local alerts on student devices 1 day before, 30 minutes before, and 15 minutes (or user-customized) before event start, backed by in-app notifications.

**Tech Stack:**
- Flutter 3.24+ / Dart 3.4+
- Flutter Riverpod 2.5.1
- Supabase PostgreSQL (RLS, RPCs, Realtime)
- `flutter_local_notifications: ^19.5.0` + `timezone: ^0.9.4`
- Firebase Cloud Messaging (FCM v1)

**Spec:** In-line v3.0 Specification: Circle Enhancement (Club Head Event Logging, Join by Code, and Smart Scheduled Alarms).

---

## Global Constraints

- Must preserve backwards compatibility with existing Circle models and posts.
- Role-based permissions: Only approved `lead`/`club_head` members of that specific circle (e.g., *ISTE TKMCE*) and platform admins can create events.
- Event Codes must be uppercase alphanumeric, 6-8 characters long, collision-resistant (e.g. `ISTE-7492`), and easy to share.
- Local alarms must handle past dates gracefully (if user joins within 30 minutes of event start, past reminder triggers are safely skipped without throwing errors).
- All UI components must respect TKMingle's Sora font family, dual dark/light theme tokens (`AppColors`), and responsive padding.

---

## Review Focus

1. **Stale/Past Event Codes:** A student enters a code for an event that has already concluded or was cancelled; system must cleanly reject with an informative error rather than scheduling invalid alarms.
2. **Device Reboot / Offline Scheduling:** Scheduled local alarms must be resilient to device reboots (using Android `RECEIVE_BOOT_COMPLETED` permission) and time zone shifts.
3. **Unauthorized Event Creation:** A non-approved member or member of a different circle attempts to invoke the event creation endpoint; server-side RLS and RPC checks must reject with 403 Forbidden.
4. **Duplicate Joins:** A student repeatedly enters the same event code; system must idempotently acknowledge existing registration without duplicating scheduled alarm notifications.
5. **Short-Notice RSVP:** A student joins an event 20 minutes before it starts; the 1-day and 30-minute alarms are in the past; only the 15-minute (or immediate confirmation) alarm should be scheduled.

---

## File Structure

```
supabase/
  └── migrations/
      └── 20261124000001_v3_circles_events_and_clubheads.sql  # Schema, RLS, RPCs for events & roles

mobile/
  ├── pubspec.yaml                                            # Add timezone dependency
  ├── lib/
  │   ├── core/
  │   │   └── services/
  │   │       └── event_alarm_service.dart                    # Smart local alarm & notification scheduler
  │   ├── data/
  │   │   ├── models/
  │   │   │   ├── circle_event_model.dart                     # Event & attendee data models
  │   │   │   └── club_head_request_model.dart                # Club head nomination model
  │   │   └── repositories/
  │   │       ├── circle_events_repository.dart               # Abstract interface & local/remote impls
  │   │       └── supabase_circle_events_repository.dart      # Supabase implementation
  │   ├── state/
  │   │   └── circle_events_provider.dart                     # Riverpod state management
  │   └── ui/
  │       ├── screens/
  │       │   ├── circles/
  │       │   │   ├── circles_screen.dart                     # Enhanced with "Join Event by Code" action
  │       │   │   ├── circle_detail_screen.dart               # Added Events tab & "+ Log Event" button
  │       │   │   ├── create_circle_event_screen.dart         # Club Head event creation & code generator
  │       │   │   ├── join_event_modal.dart                   # Code entry bottom sheet & preview card
  │       │   │   ├── event_detail_screen.dart                # Event info, countdown, and reminder settings
  │       │   │   └── request_club_head_dialog.dart           # Student nomination request dialog
  │       │   └── admin/
  │       │       └── club_head_approvals_screen.dart         # Admin review & approval dashboard
  └── test/
      ├── data/
      │   └── circle_events_test.dart                         # Unit tests for code validation & event parsing
      └── services/
          └── event_alarm_service_test.dart                   # Unit tests for alarm reminder timing calculations
```

---

## Tasks

### Task 0: Baseline All-in-All Reverification & Push Notification Test Suite

**Files:**
- Modify: `mobile/test/app_test.dart`
- Modify: `mobile/lib/ui/screens/tea/spill_the_tea_screen.dart`

- [x] **Step 1:** Rerun full Flutter test suite across all subsystems:
  - Auth repository seeding & campus domain restriction.
  - Student Discovery & cross-department filters.
  - Mutual connection request lifecycle (pending_sent, pending_received, connected).
  - Circle membership & community post creation.
  - Realtime messaging, conversation channels, and timestamps.
  - Account isolation and session clearing.
  - Avatar system (24 brand presets & gradients).
  - Password reset and update.
  - Campus Notification Center: unread counting, read marking, and bulk operations.
  - *Result: 11/11 tests passing green.*
- [x] **Step 2:** Clean up all static analysis warnings in `mobile/lib`:
  - Resolved 10 `prefer_const_constructors` / `prefer_const_literals` issues in `spill_the_tea_screen.dart`.
  - Executed `flutter analyze` -> *No issues found (100% clean).*

---

### Task 1: Supabase Database Migration for Events, Club Heads, and Join Codes

**Files:**
- Create: `supabase/migrations/20261124000001_v3_circles_events_and_clubheads.sql`

- [ ] **Step 1:** Create `circle_head_requests` table tracking nominations for specific circles:
  - Columns: `id (UUID)`, `circle_id (UUID)`, `user_id (UUID)`, `reason (TEXT)`, `status ('pending' | 'approved' | 'rejected')`, `reviewed_by (UUID)`, `created_at`, `reviewed_at`.
- [ ] **Step 2:** Create `circle_events` table:
  - Columns: `id (UUID)`, `circle_id (UUID)`, `title (TEXT)`, `description (TEXT)`, `venue (TEXT)`, `banner_url (TEXT)`, `start_time (TIMESTAMPTZ)`, `end_time (TIMESTAMPTZ)`, `join_code (VARCHAR(12) UNIQUE)`, `created_by (UUID)`, `status ('scheduled' | 'live' | 'completed' | 'cancelled')`, `created_at (TIMESTAMPTZ)`.
  - Add unique uppercase constraint or index on `join_code`.
- [ ] **Step 3:** Create `circle_event_attendees` table:
  - Columns: `id (UUID)`, `event_id (UUID)`, `user_id (UUID)`, `custom_reminder_minutes (INT DEFAULT 15)`, `joined_at (TIMESTAMPTZ)`.
  - Add unique constraint on `(event_id, user_id)`.
- [ ] **Step 4:** Write RPC `join_circle_event_by_code(p_code TEXT)`:
  - Finds event by uppercase code.
  - Inserts into `circle_event_attendees` on conflict do nothing.
  - Inserts into `circle_members` on conflict do nothing (so joining event automatically joins circle).
  - Returns complete event details with circle name.
- [ ] **Step 5:** Write RPC `approve_club_head(p_request_id UUID, p_approve BOOLEAN)`:
  - Checks `is_admin(auth.uid())`.
  - Updates `circle_head_requests` status to approved/rejected.
  - If approved, updates `circle_members.role = 'lead'` for that `circle_id` and `user_id`.
- [ ] **Step 6:** Add RLS policies for `circle_events` (Select: public/members; Insert/Update: admins or approved circle heads).

---

### Task 2: Models & Core Event Repository in Flutter

**Files:**
- Modify: `mobile/pubspec.yaml` (add `timezone: ^0.9.4`)
- Create: `mobile/lib/data/models/circle_event_model.dart`
- Create: `mobile/lib/data/models/club_head_request_model.dart`
- Create: `mobile/lib/data/repositories/circle_events_repository.dart`
- Create: `mobile/lib/data/repositories/supabase_circle_events_repository.dart`
- Create: `mobile/test/data/circle_events_test.dart`

- [ ] **Step 1:** Write unit test in `circle_events_test.dart` asserting:
  - Code normalization (trims whitespace, converts to uppercase).
  - JSON serialization/deserialization for `CircleEventModel`.
  - Attendee countdown and status computation (`isUpcoming`, `isLive`, `isEnded`).
- [ ] **Step 2:** Add `timezone: ^0.9.4` to `mobile/pubspec.yaml` and update dependencies.
- [ ] **Step 3:** Implement `CircleEventModel` with fields: `id`, `circleId`, `circleName`, `title`, `description`, `venue`, `bannerUrl`, `startTime`, `endTime`, `joinCode`, `createdBy`, `attendeeCount`, `isAttending`, `customReminderMinutes`.
- [ ] **Step 4:** Implement `ClubHeadRequestModel` for tracking club head applications.
- [ ] **Step 5:** Define `CircleEventsRepository` interface:
  - `Future<List<CircleEventModel>> getEventsForCircle(String circleId)`
  - `Future<CircleEventModel?> getEventByCode(String code)`
  - `Future<CircleEventModel> joinEventByCode(String code, {int customReminderMinutes = 15})`
  - `Future<CircleEventModel> createEvent({...})`
  - `Future<void> requestClubHeadRole({required String circleId, required String reason})`
  - `Future<bool> isUserClubHead(String circleId, String userId)`
- [ ] **Step 6:** Implement `SupabaseCircleEventsRepository` implementing all Supabase RPC and table calls with `LocalCircleEventsRepository` mock fallback for local testing.
- [ ] **Step 7:** Run `flutter test test/data/circle_events_test.dart` and confirm tests pass.

---

### Task 3: Smart Local Alarm & Multi-Tier Reminder Engine

**Files:**
- Create: `mobile/lib/core/services/event_alarm_service.dart`
- Create: `mobile/test/services/event_alarm_service_test.dart`
- Modify: `mobile/android/app/src/main/AndroidManifest.xml` (Ensure `RECEIVE_BOOT_COMPLETED`, `SCHEDULE_EXACT_ALARM`, and `USE_EXACT_ALARM` permissions are present)

- [ ] **Step 1:** Write unit test in `event_alarm_service_test.dart`:
  - Calculate reminder target times given an event start time:
    - 24 hours prior (1 day before)
    - 30 minutes prior
    - 15 minutes (or custom minutes e.g., 45m) prior
  - Verify that if the event is 20 minutes away, the 1-day and 30-min triggers are skipped, and only future alarms are scheduled.
  - Verify unique notification ID generator for each event tier: `(event.hashCode * 10) + tier`.
- [ ] **Step 2:** Implement `EventAlarmService`:
  - Initialize `timezone` data (`tz.initializeTimeZones()`).
  - Configure notification channel: `tkmingle_event_reminders` with `Importance.max`, `Priority.high`, alarm vibration pattern, and custom ringtone support.
  - Method `scheduleEventAlarms(CircleEventModel event, {int customMinutes = 15})`:
    - Tier 1: 1 Day Before (`event.startTime.subtract(Duration(days: 1))`)
      - Title: `📅 Tomorrow: ${event.title}`
      - Body: `${event.circleName} event starts tomorrow at ${timeFormatted} at ${event.venue}!`
    - Tier 2: 30 Minutes Before (`event.startTime.subtract(Duration(minutes: 30))`)
      - Title: `⏰ 30 Mins Reminder: ${event.title}`
      - Body: `Get ready! ${event.title} begins in 30 minutes at ${event.venue}.`
    - Tier 3: Custom/15 Minutes Before (`event.startTime.subtract(Duration(minutes: customMinutes))`)
      - Title: `🚨 Starting in ${customMinutes} Mins: ${event.title}`
      - Body: `Head over now to ${event.venue}! The event is starting shortly.`
  - Method `cancelEventAlarms(String eventId)`: cancels the 3 alarm IDs when leaving an event.
- [ ] **Step 3:** Run `flutter test test/services/event_alarm_service_test.dart` to verify scheduling computations.

---

### Task 4: State Management & Riverpod Providers

**Files:**
- Create: `mobile/lib/state/circle_events_provider.dart`
- Modify: `mobile/lib/state/circle_provider.dart`

- [ ] **Step 1:** Create `circleEventsRepositoryProvider`.
- [ ] **Step 2:** Create `circleEventsListProvider(circleId)` fetching scheduled and live events for a specific circle.
- [ ] **Step 3:** Create `userAttendingEventsProvider` fetching all events the current student has joined.
- [ ] **Step 4:** Create `isClubHeadProvider(circleId)` evaluating if the current user has approved `lead` status for the circle (e.g. *ISTE TKMCE*).
- [ ] **Step 5:** Create `pendingClubHeadRequestsProvider` for the campus admin panel.

---

### Task 5: "Join Event via Code" Screen & Bottom Sheet

**Files:**
- Create: `mobile/lib/ui/screens/circles/join_event_modal.dart`
- Modify: `mobile/lib/ui/screens/circles/circles_screen.dart`

- [ ] **Step 1:** Add a prominent **"🎟️ Join Event by Code"** button/banner on the `CirclesScreen` AppBar and header.
- [ ] **Step 2:** Build `JoinEventModal`:
  - Uppercase formatted code input field with auto-capitalization (e.g. `ISTE-9842`).
  - "Verify Code" state: shows live preview card of the event:
    - Circle badge & name (*ISTE TKMCE*)
    - Event Title & Venue (*Civil Seminar Hall*)
    - Date & Time countdown
  - Reminder preference selector: 
    - Checkbox: "1 Day Before"
    - Checkbox: "30 Mins Before"
    - Dropdown: "Final Call" (10m, 15m, 30m, 60m before)
  - Action Button: **"Confirm & Set Smart Alarms"**.
- [ ] **Step 3:** On confirmation:
  - Invokes `joinEventByCode`.
  - Invokes `EventAlarmService.scheduleEventAlarms`.
  - Refreshes `circleEventsListProvider` and `joinedCirclesProvider`.
  - Displays celebration snackbar: *"🎉 You're in! Reminders set for 1 day, 30m, and 15m before the event."*

---

### Task 6: Club Head Event Creation & Code Generator Screen

**Files:**
- Create: `mobile/lib/ui/screens/circles/create_circle_event_screen.dart`
- Create: `mobile/lib/ui/screens/circles/request_club_head_dialog.dart`
- Modify: `mobile/lib/ui/screens/circles/circle_detail_screen.dart`

- [ ] **Step 1:** In `circle_detail_screen.dart`, add a TabBar:
  - Tab 1: **"Discussions & Feed"**
  - Tab 2: **"Events & Workshops"**
- [ ] **Step 2:** Display an event list under the Events tab:
  - Event cards showing Date badge, Title, Venue, Attendee count, and "Registered" indicator.
- [ ] **Step 3:** If `ref.watch(isClubHeadProvider(circleId))` is true (or admin):
  - Show floating action button: **"+ Log New Event"**.
  - If false: Show option in Circle menu: **"Apply to be Club Head"**.
- [ ] **Step 4:** Build `CreateCircleEventScreen`:
  - Form: Event Title, Description, Venue (e.g., *APJ Hall, Civil Seminar Hall, Online*), Start Date/Time picker, End Date/Time picker.
  - Join Code Generator: Auto-generates unique prefix code (e.g., `ISTE-` + 4 random digits). Club head can tap "Refresh Code" or customize code suffix.
  - "Publish Event" action: saves event to Supabase, returns generated code in a congratulatory card.
- [ ] **Step 5:** Event Card Share Action:
  - Provides instant **"Share to TKMingle"** (copies pre-formatted message or posts to Spill the Tea / Campus Whispers).
  - Provides native **"Share Event Code"** via Android Intent (WhatsApp, Instagram, Telegram).

---

### Task 7: Campus Admin Club Head Approval Panel

**Files:**
- Create: `mobile/lib/ui/screens/admin/club_head_approvals_screen.dart`
- Modify: `mobile/lib/ui/screens/circles/circle_detail_screen.dart`

- [ ] **Step 1:** Build `ClubHeadApprovalsScreen` accessible from Admin Moderation Dashboard.
- [ ] **Step 2:** Displays pending applications listing:
  - Student Name, Roll Number, Branch & Year.
  - Requested Club/Circle (e.g. *ISTE TKMCE*).
  - Application Reason / Position (e.g. "Lead Organizer 2026-27").
- [ ] **Step 3:** Action buttons:
  - **"Approve as Club Head"**: calls `approve_club_head(requestId, true)` -> grants `lead` role.
  - **"Reject"**: calls `approve_club_head(requestId, false)`.
- [ ] **Step 4:** Trigger in-app notification to the student: *"Congratulations! You have been approved as Club Head for ISTE TKMCE. You can now log events and generate event codes."*

---

### Task 8: End-to-End Verification & Notification Test

**Files:**
- Create: `mobile/test/integration/circle_events_flow_test.dart`

- [ ] **Step 1:** Execute Flutter unit and widget tests:
  - Run `flutter test test/data/circle_events_test.dart`
  - Run `flutter test test/services/event_alarm_service_test.dart`
- [ ] **Step 2:** Validate static analysis:
  - Run `flutter analyze` across `mobile/lib` to guarantee zero errors or missing imports.
- [ ] **Step 3:** Verify notification permissions on Android 13+ (POST_NOTIFICATIONS, SCHEDULE_EXACT_ALARM).
- [ ] **Step 4:** Verify code sharing format and deep-link payload compatibility.
