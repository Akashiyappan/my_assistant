# Sky Assistant

Sky Assistant is a Flutter utility app for travel, media, productivity, and everyday finance.

## Features

- **Destination Alarm:** adaptive location checks, background monitoring, reusable recent destinations, and a configurable 1, 2, 5, or 10 km arrival radius.
- **GPS Speedometer:** live GPS speed in km/h or mph.
- **Video to Audio:** extracts audio from supported video files.
- **Quick Notes:** create, edit, pin, and search notes.
- **Smart Reminders:** schedule one-time or daily, weekly, and monthly reminders; choose low, normal, or high priority; set vibration from 0 to 15 seconds (5 seconds by default); and mark reminders complete. Android supports the selected vibration duration. iOS applies its system notification vibration behavior.
- **Expense Calculator:** organize expenses by group, split an expense among named participants, and review net settle-up balances.
- **Document Reader:** open supported PDF, Word, and PowerPoint files.
- **Data portability:** export structured notes, reminders, groups, expenses, and recent activity as JSON and restore a backup from Settings.
- **Saved-item search:** search notes, expenses, expense groups, and reminders from the home search field.

## Storage and privacy

Structured utility data is stored locally and backed up to Cloud Firestore when Firebase is configured. Anonymous Firebase sign-in currently ties cloud data to the installation; it does not support account-based cross-device recovery. Use **Settings → Export backup** to move a copy between installations. Media files and active journey state remain on the device.

Configure Firebase Authentication with Anonymous sign-in and create a Cloud Firestore database. Deploy the included rules with `firebase deploy --only firestore:rules`.

## Destination alarm behavior

Android uses a location foreground service and adaptive one-shot checks. It may require background location and battery-optimization exemption to keep checking after the app leaves the foreground. Force-stopping the app cancels monitoring.

iOS uses adaptive checks while the app is open, plus native region monitoring and significant location changes in the background. iOS determines when background events are delivered, so region alerts can arrive late. The alarm is delivered through notifications; Focus and silent settings may affect audibility.

Location checks use higher accuracy as the destination approaches. Outdated or low-confidence fixes are retried. Notification and location permission guidance is available in Settings.

## Build

```sh
flutter pub get
flutter build apk --debug
flutter build appbundle --release
```

iOS builds require macOS. Before publishing, configure the permanent application ID and release signing, and review the platform permission declarations for background location and notifications.
