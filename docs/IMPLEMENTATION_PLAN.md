# Fieldlog implementation plan

## Required workflow

An agent opens today’s visits, taps Log visit, enters a shop name, outcome and note, then saves. Return to the list only once SQLite commits. List today's local visits newest first, with sync status per row. No API contract or credentials are required.

## Decisions

- Flutter and Material 3 for Android and iOS, Riverpod for state. Keep outcome as free text and the note optional.
- Use the visit row as the queue. Assign a UUID once, store a timestamp and leave the acknowledgement time null until the local stub succeeds. No remote reads or separate queue.
- Listen for connectivity changes. Serialize uploads, bound waits and retry on launch, resume, reconnect, a timer or manual refresh. Include pending rows from earlier days.
- Prioritize the optional retry test and a short demo if the emulator is available. Defer photos to keep the write path small.

## Acceptance checks

| Scenario | Expected result |
| --- | --- |
| Fresh install | Empty state and accessible form, including offline |
| Invalid form or failed local save | Explain the issue and retain entered text |
| Offline save and restart | Visit remains visible and pending |
| Failure or timeout | Keep row and ID. Manual retry can acknowledge the same visit |
| Reconnect or concurrent triggers | Drain pending visits once without overlapping uploads |
| New local day | Hide prior days from the list and keep their pending visits eligible |

Run format, analysis, tests and a debug APK build. Exercise the flow on Android. Document setup, results, trade-offs and interview notes. Review files before any public release.
