# FieldLog

A field agent logs shop visits all day, often with no signal. Visits are
saved on the phone first, so nothing is lost when the network drops, and
each one shows whether it has reached the server.

Flutter, sqflite for local storage, no backend (the sync endpoint is a stub).

## Run it

```
flutter pub add sqflite path uuid
flutter run
```

Tap **Log visit**, fill the shop name and outcome, save. The visit appears on
today's list straight away, marked **Pending**. Tap the cloud icon in the app
bar to sync. The stub endpoint fails about one time in four on purpose, so
you will see **Retry** on some visits; the app retries on its own, backing off
from 5 seconds to a minute, and they go through.

## Test

```
flutter test
```

`test/sync_test.dart` covers the part worth covering: when a send fails the
visit is marked failed and is retried on the next sync, and one failure does
not stop the other visits in the queue.

## How it fits together

| File | What it does |
| --- | --- |
| `lib/models/visit.dart` | The visit and its sync state (pending, synced, failed) |
| `lib/data/visit_database.dart` | The only file that touches sqflite: table, insert, today's visits, unsynced queue, state changes |
| `lib/screens/today_screen.dart` | Today's visits, the sync badge on each, sync button |
| `lib/screens/log_visit_screen.dart` | The form; saves locally, then hands off to sync |
| `lib/sync/sync_service.dart` | The only file that knows about the network; sends the unsynced queue, marks each result |

The save path is deliberately local-first: `_save()` writes to sqflite and
pops, and the list screen triggers a sync after that. A dead zone therefore
changes what a visit's state is, never whether it exists.

## What I would do next

The stub sender is the weak point: it is a `Random` check, not a real
endpoint. Next I would put an actual `POST /visits` behind the same
`VisitSender` type, add exponential backoff with a cap, and trigger sync on
connectivity change instead of only on tap. After that: the photo stretch,
and a `synced_at` reconciliation pass so a visit edited on two devices
cannot overwrite a newer one.

## Built with

Flutter and Codex. The plan and the file boundaries came first; the code
followed it.
