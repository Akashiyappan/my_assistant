# Sky Assistant

Rings a loud alarm, with vibration and a notification, when you get within 5 km
of a destination. Location is read with single one-shot fixes at an interval
that shortens as you get closer. No maps, streams, history or backend.

## Checking intervals

| Distance to destination | Next check | Requested accuracy |
|---|---|---|
| Above 100 km | 30 minutes | low |
| 50–100 km | 15 minutes | low |
| 25–50 km | 2 minutes | medium |
| 10–25 km | 1 minute | medium |
| 5–10 km | 30 seconds | high |
| 5 km or less | alarm | |

The first check, and any check after a failure, uses high accuracy. A low or
medium request that times out is repeated once with high accuracy. Rules are in
`lib/src/core/polling_policy.dart`.

## Accuracy and failures

- A fix is trusted if its error is at most 5 km (beyond 50 km away), 1 km
  (10–50 km) or 200 m (closer). Fixes older than 2 minutes are rejected.
- An imprecise fix still rings if its whole error circle is inside the radius,
  or after 3 in a row inside it.
- GPS off, permission removed, no signal: the journey stays armed, a warning is
  posted, and the check is retried (30 s, slowing to 2 min after 5 failures,
  never slower than the normal interval).

## Background behaviour

### Android

A location foreground service runs the checks. Each check schedules the next one
with a one-shot timer. The service holds a partial wake lock so the timer fires
with the screen off; this costs some battery even between checks. It restarts
after being killed or after a reboot (reboot needs "Allow all the time"
location). If a check is overdue by 3 minutes, a scheduled watchdog
notification warns the user.

Force-stopping the app cancels everything, including the watchdog. Some vendor
battery managers behave the same way.

### iOS

iOS does not run timers for suspended apps, and this app does not claim it does.

- While the app is running in the foreground: the adaptive schedule above.
- Otherwise: native region monitoring (5 km around the destination) and
  significant location changes. These need "Always" location access.
- The alarm is a series of 10 notifications, 30 s apart, with a 28 s sound. The
  silent switch and Focus modes can mute it. Overriding them needs Apple's
  Critical Alerts entitlement.
- Region events can arrive late, typically after crossing well into the region.

## Known limit of the interval table

Above 100 km the next check is 30 minutes away. Anything faster than about
190 km/h that starts just over 100 km out could pass the 5 km mark before it.

## Build and test

```
flutter test
flutter build apk --debug
flutter build apk --release --split-per-abi
```

For a Google Play release, use `flutter build appbundle --release` so Play can
deliver only the device's native architecture. The split APK command above
creates separate APKs; most Android phones use `app-arm64-v8a-release.apk`.

iOS must be built on macOS.

Before publishing to a store: confirm the application id is the permanent ID
you want to publish, configure release signing, and expect review questions
about background location, exact battery optimisation exemption and full
screen intent permissions.

## Firebase backup

Android uses the Firebase app registered as `com.sky.helper` in project
`sky-helper-f8689`. The app backs up structured utility data (expense groups,
expenses, voice notes and recent activity) to the signed-in user's Firestore
document, as well as the last selected destination. With the current anonymous
sign-in setup, that account is specific to this installation; it does not
provide cross-device recovery. Active alarm state and media files stay on the
device and are not stored in Firestore.

Before cloud backup works, create a Cloud Firestore database in the Firebase
console, enable **Authentication → Sign-in method → Anonymous**, and deploy the
included rules with `firebase deploy --only firestore:rules`. If Firebase is
unavailable, the app continues using its local preferences store.
