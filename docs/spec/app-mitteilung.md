# Journey: Open an App-Mitteilung

Persona: the Main Operator. Screens: the iOS Lock Screen and Notification Centre, then Status (`/status`) of depot.grekko.de.

## Payload (contract, `docs/briefs/handoff-depot-native.md`)

```json
{
  "aps": {
    "alert": { "title": "Depot", "body": "Dokumente +3 · Ausführungen +2\nPrüfung rot: Bestand ING" },
    "sound": "default",
    "thread-id": "depot",
    "interruption-level": "time-sensitive"
  },
  "path": "/status"
}
```

Sent by `bin/push --notify` on the Mac, the same title and text as its Pushover message (`PushNotice.for_run`); `time-sensitive` for a broken run or a red Prüfung, else `active`. The app has no Time Sensitive Notifications entitlement (skipped 2026-11-11), so iOS delivers a `time-sensitive` one as a normal notification: it doesn't break through Focus.

## Acceptance criteria

- **AM-1** Given an App-Mitteilung with `path`, when the Main Operator taps it (app closed, in background or open), then the app shows that page (base URL + `path`) pushed onto the current stack.
- **AM-2** Given a `path` that is not relative (doesn't start with `/`, starts with `//`, or has a scheme), or none, then the app shows Status. A push never loads a foreign site.
- **AM-3** Given the app was not running, when an App-Mitteilung is tapped, then the app launches and opens its target once the first page is ready, also after an Anmeldung.
- **AM-4** Given the app is open, when an App-Mitteilung arrives, then it shows as a banner with sound.
- **AM-5** Given a long body (several red Prüfungen), then the expanded notification shows all its lines.

## Kit tests

Parsing `userInfo` into a target (`.page(path)`, `.status`) with every case of `AM-1`, `AM-2`, from the payload files in `docs/spec/payloads/`, which also feed `xcrun simctl push`.
