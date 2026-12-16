# Zero Recap — Movie Recap Studio

Native **Android** app built with **Flutter + Kotlin**. Turn a movie into a
shareable recap, from zero: arrange scenes, write narration, hear it through
text-to-speech, and render an MP4 — all on device.

Mobile shell: compact top bar (brand + language toggle) and a Material 3
bottom navigation bar — Home · Studio · HTML · TTS · Settings. Phone-first
layout at 360 dp with a horizontally scrollable editor tool dock on Studio.

## Pages

| Tab | File | What it does |
|-----|------|--------------|
| Get started | `lib/pages/start_page.dart` | Landing, steps, demo project |
| Movie Studio | `lib/pages/editor_page.dart` | **Movie Live Box** main screen; scene timeline; social-app style bottom tool dock; subtitles; Auto Scene; style; Render System |
| HTML to Video | `lib/pages/html_page.dart` | HTML/CSS templates → live preview → MP4 |
| TTS Studio | `lib/pages/tts_page.dart` | SRT input + live SRT stream, device voices, Gemini TTS (WAV), history |
| Settings | `lib/pages/settings_page.dart` | EN/Myanmar, Gemini API, Movie Scene / Render / App / Admin about |

## Screenshots

Phone UI rendered from the real app widgets (360 × 800 dp).

| Get started | Movie Studio | HTML to Video | TTS Studio | Settings |
|---|---|---|---|---|
| ![](screenshots/en-01-get-started.png) | ![](screenshots/en-02-movie-studio.png) | ![](screenshots/en-03-html-to-video.png) | ![](screenshots/en-04-tts-studio.png) | ![](screenshots/en-05-settings.png) |

Myanmar (မြန်မာ):

| Get started | Movie Studio | Settings |
|---|---|---|
| ![](screenshots/my-01-get-started.png) | ![](screenshots/my-02-movie-studio.png) | ![](screenshots/my-05-settings.png) |

## Rendering pipeline

1. **MediaCodec** (`Mp4Renderer.kt`) draws every recap frame with Android Canvas
   and encodes H.264 → MP4 (method channel `renderScenes`).
2. **Audio mux** (`AudioMuxer.kt`) muxes the narration track onto the render
   with MediaMuxer (WAV narration is transcoded to AAC with MediaCodec).
3. **Media3 Transformer** (`Media3VideoRenderer.kt`) transforms an imported
   movie clip to the project resolution (method channel `transformClip`).

Supporting services: `GeminiService` (TTS WAV), `TtsService` (flutter_tts),
`FileService` (file_picker), `NativeBridge` (platform channel).

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Android toolchain: JDK 17 + Android SDK (minSdk 24). State persists locally in
SharedPreferences; no account, no server.
