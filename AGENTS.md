# Zero Recap — Movie Recap Studio (Android)

## Stack
- Flutter (Dart) UI + Kotlin platform code.
- Native renderers live in `android/app/src/main/kotlin/com/zerorecap/zero_recap/`.
- Rendering: MediaCodec canvas renderer (`Mp4Renderer.kt`) for scene recaps,
  a native MediaMuxer audio muxer (`AudioMuxer.kt`, WAV PCM -> AAC) and
  Media3 Transformer (`Media3VideoRenderer.kt`) for movie-clip transform mode.
- Platform channel: `com.zerorecap/native` (`renderScenes`, `transformClip`, `muxAudio`).

## Pages (tabs, `RootShell` IndexedStack)
0 Get started — `lib/pages/start_page.dart`
1 Movie Studio — `lib/pages/editor_page.dart` (Live Box main screen + social-style bottom dock)
2 HTML to Video — `lib/pages/html_page.dart`
3 TTS Studio — `lib/pages/tts_page.dart`
4 Settings — `lib/pages/settings_page.dart`

## Core files
- `lib/state.dart` — `AppController` (ChangeNotifier); state persisted with
  SharedPreferences under `zero_recap_state_v2`; also render/TTS/Google services.
- `lib/models.dart` — `Project`, `Scene`, `SceneStyle`, `ImageStyle`, `Cue`,
  `TtsEntry`, looks/transitions/fonts constants, SRT/TXT parsers.
- `lib/i18n.dart` — EN/MY string tables, `tr(lang, key, [vars])`.
- `lib/widgets/scene_painter.dart` — canvas scene renderer used live box/preview.
- `lib/services/` — `file_service.dart`,
  `gemini_service.dart`, `native_bridge.dart`, `tts_service.dart`.

## Build & verify
```bash
export PATH="$HOME/flutter/bin:$PATH"
export JAVA_HOME=/opt/jdk17 ANDROID_HOME=/opt/android-sdk
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```
- minSdk 24.
- Widget tests: `test/widget_test.dart` (SRT parser, auto scenes, shell+editor).