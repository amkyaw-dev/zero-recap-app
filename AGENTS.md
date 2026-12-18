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
## Nara ONNX models (real, on-device)
- Models downloaded from Hugging Face direct files into `<documents>/NaraModels/<id>/`
  (no zip): `nara_models.dart` has `NaraModelFile`/`NaraModelSpec`/catalog with
  HTTP Range resume `NaraModels.download()`. No archive/sherpa dependency.
- TTS (Nara Mini v1, 4 voices shoon/thazin/ko-banyar/htet-myat): each voice is 3
  files `encoder.onnx` (78 MB) + `decoder.onnx` (112 MB) + `voice.json` from
  `YeeNyunn/nara-mini-v1/onnx/<voice>/`. Engine: `onnxruntime` Flutter plugin
  v1.4.1 (bundles libonnxruntime.so; Android minSdk 21 < app's 24). Pipeline in
  `nara_onnx.dart`: text → `nara_frontend.dart` (G2P) → tokens → style picked by
  `argmin(|centers - token count|)` → encoder(tokens[1,N] int64, style[1,256]) →
  durations/prosody/text → decoder → audio float32 @24000 Hz → WAV.
  Reference parity verified: `test/nara_tts_probe_test.dart` (84000 samples =
  Python). `synthesizeToWav` inserts 4800 samples silence between sentence pieces.
- ASR (Nara sar, from `YeeNyunn/nara-sar`): `sar.json` + `language.lm` (84 MB,
  `NARALM01` custom format: header json at offset 12, then 6 blocks big-endian
  (`keyWidth` 1) key+2 floats) + `onnx/acoustic.onnx` (366 MB, int8 logits per
  frame \~50 Hz). Dart port of `sar_decoder.py`: CTC prefix beam (beam=16,
  topk=10, alpha=0.6) + syllable gate; verified byte-identical to Python in
  `test/nara_sar_probe_test.dart`. Uses `OrtValueTensor.createTensorWithDataList`
  on frame slices (avoid createTensorFromList for big tensors).
- KT notes: `_run` outputs null → all outputs; release inputs + outputs in
  finally; LM binary search compare must be byte-big-endian and low/high branch
  order is `cmp<0 → high=middle`, `cmp>0 → low=middle+1`.
- Setting a TTS voice: `NaraModels.voiceShoon/Thazin/Kobanyar/Htetmyat`; state
  `setNaraVoice(id)`; default `data.naraVoiceId = 'nara_v1_shoon'`.
- Tests need the model files under /tmp (probe tests `markTestSkipped` otherwise);
  frontend parity test is self-contained via bundled TSV assets.
