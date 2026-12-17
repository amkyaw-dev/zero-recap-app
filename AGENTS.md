# Zero Recap — Movie Recap Studio (Android)

## Stack
- Flutter (Dart) UI + Kotlin platform code.
- Native renderers live in `android/app/src/main/kotlin/com/zerorecap/zero_recap/`.
- Rendering: MediaCodec canvas renderer (`Mp4Renderer.kt`) for scene recaps,
  a native MediaMuxer audio muxer (`AudioMuxer.kt`, WAV PCM -> AAC) and
  Media3 Transformer (`Media3VideoRenderer.kt`) for movie-clip transform mode.
- Platform channel: `com.zerorecap/native` (`renderScenes`, `transformClip`, `muxAudio`, `videoFrame`).

## Pages (tabs, `RootShell` IndexedStack)
0 Get started — `lib/pages/start_page.dart`
1 Movie Studio — `lib/pages/editor_page.dart` (Live Box main screen + social-style bottom dock)
2 HTML to Video — `lib/pages/html_page.dart`
3 TTS Studio — `lib/pages/tts_page.dart`
4 Settings — `lib/pages/settings_page.dart`

## Core files
- `lib/state.dart` — `AppController` (ChangeNotifier); state persisted with
  SharedPreferences under `zero_recap_state_v2`; also render/TTS/Google services.
  Background jobs: `BgJob` list on the controller; `runSceneScriptJob` (Nara sar,
  Gemini + built-in planner fallback) and `runNarrationJob` (Nara v1, Gemini TTS
  WAV or device voice) run while navigating; Studio shows `bg-job-strip`.
- `lib/pages/editor_livebox.dart` — Movie Live Box is the Studio main screen
  (playback, project title, media chips, job strip). `Scene.visualPath` picks
  scene image, else extracted movie frame (`videoFramePath`).
- `lib/models.dart` — `Project`, `Scene`, `SceneStyle`, `ImageStyle`, `Cue`,
  `TtsEntry`, looks/transitions/fonts constants, SRT/TXT parsers.
- `lib/i18n.dart` — EN/MY string tables, `tr(lang, key, [vars])`.
- `lib/widgets/scene_painter.dart` — canvas scene renderer used live box/preview.
- `lib/services/` — `file_service.dart`,
  `gemini_service.dart`, `native_bridge.dart`, `tts_service.dart`.

## Build & verify
```bash
export PATH="$HOME/flutter/bin:$PATH"
export JAVA_HOME=$HOME/jdk17 ANDROID_HOME=$HOME/android-sdk ANDROID_SDK_ROOT=$HOME/android-sdk
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```
- Toolchain in this workspace (rebuilt by script, wiped on env reset):
  Flutter 3.50.3 at `$HOME/flutter`, JDK 17 at `$HOME/jdk17`, Android SDK
  (platforms;android-35, build-tools;35.0.0, ndk 28.0.13004108) at
  `$HOME/android-sdk`. Flutter download path:
  `https://storage.googleapis.com/flutter_infra_release/releases/stable/linux/flutter_linux_3.50.3-stable.tar.xz`.
- minSdk 24.
- Tests: `test/widget_test.dart` (SRT parser, auto scenes, scene media fields,
  clip import, Nara sar background job, localized demo, shell+editor).
- Preview goldens: temporary harness with `matchesGoldenFile` + `--update-goldens`
  (fonts loaded in `setUpAll`); copy PNGs to `screenshots/`, delete harness after.
- Do not construct `AudioPlayer` eagerly in widget state (throws
  MissingPluginException in tests); create it lazily on first playback.