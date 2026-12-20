# Fieldlog

A two-screen Flutter app for field agents who visit shops with intermittent signal. Log a visit in airplane mode, close the app and open it again. The visit stays on the phone and syncs when a network returns.

[Watch the 25-second Android demo](docs/media/fieldlog.mp4)

<p>
  <img src="docs/media/log-visit.png" width="30%" alt="Entering a shop visit in airplane mode">
  <img src="docs/media/offline.png" width="30%" alt="One pending visit and one synced visit while offline">
  <img src="docs/media/synced.png" width="30%" alt="Both visits synced after reconnecting">
</p>

## Run

Use Flutter 3.44.2 stable with Dart 3.12.2 (the versions used here), an Android SDK and a running Android emulator or connected phone. From the repository root, run

```sh
flutter run
```

Flutter resolves the locked packages automatically. The first build needs internet for packages and platform tooling. With multiple targets, run `flutter devices` and use `flutter run -d <device-id>`. The iOS target requires macOS and Xcode. No account, API key or server is needed.

## Try the assignment

1. Turn on airplane mode and disable Wi-Fi. Open **Today’s visits**.
2. Tap **Log visit**, enter a shop name and an outcome, add a note if useful and save. The new visit appears first with a **Pending** badge.
3. Force-stop the app and reopen it while offline. The same entry is still there.
4. Restore connectivity. Watch **Pending** change to **Synced** and check the last sync time. You can also pull down or tap the sync icon.

For a reproducible failure, start a fresh process with the following command and save a visit while connected.

```sh
flutter run --dart-define=FAIL_FIRST_SYNC=true
```

The local stub rejects the first upload in that process. Tap **Retry** or wait for the next automatic attempt. The existing row changes status. **Synced** means the simulated endpoint acknowledged the visit. No shop data is transmitted or backed up remotely.

## Design

| Component | Responsibility |
| --- | --- |
| [Today](lib/visits/today_screen.dart) and [Log visit](lib/visits/log_screen.dart) | Material 3 screens, validation, empty state, status and retry |
| [VisitController](lib/visits/visit_controller.dart) | Riverpod state, connectivity events, refresh, app resume and local midnight |
| [VisitRepository](lib/visits/visit_repository.dart) | Coordinate local saves and a single upload loop with an eight-second timeout per request |
| [VisitStore](lib/visits/visit_store.dart) | SQLite schema, ordered queries and durable acknowledgement timestamps |

**Local first.** Saving commits one SQLite row before returning to the list. A failed local write keeps the form open. The list and its counts cover the current local calendar day, newest first. If visits from earlier days are still pending, the summary shows their count separately. Each badge and count updates as soon as SQLite records an acknowledgement.

**Recovery.** A null acknowledgement timestamp doubles as a durable queue entry. The app checks for work at launch, after a save, on resume, on a connection change, on manual refresh and every 30 seconds while work remains and the app is running. Connectivity is a hint. A timeout or rejection leaves the visit pending and stops that batch. The next run skips acknowledged rows. A new visit can be saved during sync.

**Retry safety.** A UUID is assigned once per visit. The stub accepts repeated IDs as the same visit within the process. Visits are append-only, with no remote refresh, edits or merge conflicts. A real service would need durable idempotency by ID, especially if a server accepts an upload and the client crashes before recording success.

## Check the work

```sh
flutter pub get
dart format .
flutter analyze
flutter test
flutter build apk --debug
```

[Repository tests](test/visit_repository_test.dart) reopen a real temporary SQLite file using sqflite_common_ffi. They exercise retry identity, timeouts, overlapping triggers, saves during upload and date boundaries. [Widget tests](test/visit_flow_test.dart) cover loading, empty and offline startup, validation, failed storage, a dropped signal, reconnect and manual retry.

All 11 tests passed, including landscape validation at 150% and 200% text size, per-visit progress during a batch and pending work across midnight. Flutter analysis reported no issues. On an Android 16 emulator, a visit saved in airplane mode survived a force-stop and cold start. Reconnecting changed the same visit to **Synced**. The iOS target has not been built or tested.

## Decisions and limits

- The brief leaves outcomes open, so the form uses required free text. Notes are optional. The optional photo feature is deferred.
- The in-process endpoint keeps the demo self-contained. There is no HTTP dependency. The network badge reports the device interface and cannot establish internet reachability.
- Sync runs while the app can execute. A terminated app resumes work on its next launch. Clearing app storage or uninstalling can lose local data.
- My first production change would be a durable server endpoint keyed by visit ID. I would then distinguish retryable failures from permanent errors so one rejected record cannot delay other visits, and add bounded backoff.

## Development

Codex was used to turn the dashboard brief into [acceptance checks](docs/IMPLEMENTATION_PLAN.md), scaffold the project, implement both screens and the queue, write tests, run verification and prepare documentation. See [progress and verification](docs/PROGRESS.md).
