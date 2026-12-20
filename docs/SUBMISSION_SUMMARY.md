# Fieldlog submission

Fieldlog is a two-screen Flutter app for logging shop visits without reliable signal. Each visit is saved to SQLite before sync starts. A persistent pending status, automatic retry and a manual retry button make recovery visible. The local stub requires no external service.

Run `flutter run` with a mobile target connected. Use `flutter test` to run the seven automated tests. Flutter analysis passed and the debug APK was built and exercised on an Android 16 emulator. A visit saved in airplane mode survived a force-stop and cold start, then synced automatically when connectivity returned.

I used Codex to plan the flow, implement it and check the work. I prioritized sync tests over optional photo capture. My first production improvement would be a service that durably deduplicates uploads by visit ID, including after a response is lost.
