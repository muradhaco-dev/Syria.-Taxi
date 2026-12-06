# Syria Taxi — تكسي سوريا

A taxi app for Syria: passengers see the nearest available, admin-approved
drivers and request a ride with a suggested fare; drivers register their car,
set working hours and availability; an admin approves driver registrations.

- **Stack:** Flutter (one codebase for iOS + Android) + Firebase
  (Phone Auth, Cloud Firestore, FCM notifications)
- **UI:** Arabic first, RTL
- **Scope:** all of Syria

## Status

First scaffold. The app runs in **demo mode** with sample Damascus drivers
until the real Firebase project is connected — see [SETUP.md](SETUP.md)
for the exact connection steps (Firebase Console, Google Cloud Console
for Maps SDK/API keys, `flutterfire configure`).

## Layout

- `lib/models/` — `DriverProfile` (incl. `approvalStatus`), `RideRequest`
- `lib/services/` — fare estimate (haversine + SYP pricing constants),
  Firestore-backed drivers/rides services with demo fallback
- `lib/screens/` — role selection, passenger home, driver home, admin home
- `firestore.rules` — starter security rules (incl. `admins` collection)
- `test/` — fare/haversine unit tests + widget smoke test

## Run

```bash
flutter pub get
flutter run          # demo mode until Firebase is connected
flutter test
flutter build apk --debug   # test APK for Android
```
