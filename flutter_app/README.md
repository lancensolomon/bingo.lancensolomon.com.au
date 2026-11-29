# Bingo 2.0

Development branch only; production remains on `main`. Flutter 3.41.6 is the pinned SDK. From this directory run `flutter pub get`, `flutter analyze`, `flutter test` and `flutter run`. Web, Android and iOS platform projects are committed; CI builds preview artifacts without deploying production.

Native signing, store metadata, app icons, pre-recorded announcements, custom offline caching, safe update prompts, and device testing remain outstanding. Existing JavaScript localStorage is not migrated yet. iOS unsigned output is not directly installable. Android debug APK is for testing only.

## iOS export compliance

`ITSAppUsesNonExemptEncryption` is set to `false` based on the current app and dependency review. Reassess the declaration whenever dependencies, bundled native libraries, network functionality, or cryptographic use change, and before each App Store or TestFlight submission. Update the declaration and provide Apple with any required documentation if the assessment changes.
