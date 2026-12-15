# Platform scaffolding (not yet generated)
The Flutter SDK was not available when this archive was assembled, so no genuine `android/`, `ios/` or `web/` projects exist. They were deliberately not hand-faked. The folders contain only a short note file.

Run once, from the TripFlow root:
```bash
flutter create --project-name tripflow --org com.tripflow --platforms=android,ios,web .
cd admin_web
flutter create --project-name tripflow_admin --org com.tripflow --platforms=web .
```
`flutter create .` keeps existing `lib/`, `test/`, and `pubspec.yaml`; if it prompts or replaces `lib/main.dart` or `test/widget_test.dart`, restore them with `git checkout -- lib test admin_web/lib admin_web/test` (or re-extract from the ZIP). Then delete the note files in `android/`, `ios/`, `web/`.

Afterwards: add the deep-link scheme `tripflow://` (Android intent filter, iOS URL type) used by the Stripe success/cancel URLs, and set the Android `minSdkVersion`/iOS deployment target required by the plugins.
