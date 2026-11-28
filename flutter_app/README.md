# Bingo 2.0

Development branch only; production remains on `main`. Flutter 3.41.6 is the pinned SDK. From this directory run `flutter pub get`, `flutter analyze`, `flutter test` and `flutter run`. Web, Android and iOS platform projects are committed; CI builds preview artifacts without deploying production.

Native signing, store metadata, app icons, pre-recorded announcements, custom offline caching, safe update prompts, and device testing remain outstanding. Existing JavaScript localStorage is not migrated yet. iOS unsigned output is not directly installable. Android debug APK is for testing only.
