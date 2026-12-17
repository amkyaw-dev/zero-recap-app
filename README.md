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
| Movie Studio | `lib/pages/editor_page.dart`, `editor_livebox.dart`, `editor_panels.dart` | **Movie Live Box** is the main screen: play preview, uploads (movie / image / audio / subtitles), background Nara v1 + Nara sar jobs, scene timeline, tool dock, style, Render System |
| HTML to Video | `lib/pages/html_page.dart` | HTML/CSS templates → live preview → MP4 |
| TTS Studio | `lib/pages/tts_page.dart` | **Nara v1** narration engine (Gemini TTS WAV with a saved key, otherwise device voice), SRT input + live stream, history |
| Settings | `lib/pages/settings_page.dart` | EN/Myanmar, Gemini API, Movie Scene / Render / App / Admin about |

## Screenshots

Phone UI rendered from the real app widgets (360 × 800 dp).

| Get started | Movie Studio | HTML to Video | TTS Studio |
|---|---|---|---|
| ![](screenshots/en-01-get-started.png) | ![](screenshots/en-02-movie-studio.png) | ![](screenshots/en-03-html-to-video.png) | ![](screenshots/en-04-tts-studio.png) |
| **Settings** | **Nara sar job done** | **Uploads in the live box** | |
| ![](screenshots/en-05-settings.png) | ![](screenshots/en-06-studio-jobs.png) | ![](screenshots/en-07-studio-media.png) | |

Myanmar (မြန်မာ):

| Get started | Movie Studio | Nara sar job done | Uploads in the live box |
|---|---|---|---|
| ![](screenshots/my-01-get-started.png) | ![](screenshots/my-02-movie-studio.png) | ![](screenshots/my-06-studio-jobs.png) | ![](screenshots/my-07-studio-media.png) |
| **HTML to Video** | **TTS Studio** | **Settings** | |
| ![](screenshots/my-03-html-to-video.png) | ![](screenshots/my-04-tts-studio.png) | ![](screenshots/my-05-settings.png) | |

## Studio workflow

- **Movie Live Box is the Studio main screen.** It plays the recap scene by
  scene, shows uploaded media chips and a live background-job strip.
- **Uploads:** *Movie* imports a clip, extracts a real frame with
  MediaMetadataRetriever (used as the scene visual, background preview and
  render still) and adopts the clip duration; *Image* sets the scene still;
  *Audio* plays as the project track while playing with Narrate on;
  *Subtitles* (.srt / .txt / .vtt) become timed cues synced to the playhead.
- **Nara sar — background scene script.** Picking an Auto Scene length asks
  Gemini for scene beats (title + caption) and falls back to the built-in
  scene planner; the job runs in the background so you can keep navigating.
- **Nara v1 — background TTS.** *Generate voice* on a scene (or *TTS generate*
  in TTS Studio) renders a WAV narration with Gemini TTS when a key is saved,
  otherwise speaks with the device voice. Progress shows in the job strip and
  finished narration is attached to the scene and played during preview.

## Rendering pipeline

1. **MediaCodec** (`Mp4Renderer.kt`) draws every recap frame with Android Canvas
   and encodes H.264 → MP4 (method channel `renderScenes`).
2. **Audio mux** (`AudioMuxer.kt`) muxes the narration track onto the render
   with MediaMuxer (WAV narration is transcoded to AAC with MediaCodec).
3. **Media3 Transformer** (`Media3VideoRenderer.kt`) transforms an imported
   movie clip to the project resolution (method channel `transformClip`).

Supporting services: `GeminiService` (TTS WAV, Nara sar scene script),
`TtsService` (flutter_tts), `FileService` (file_picker), `NativeBridge`
(platform channel), `audioplayers` (project audio + scene narration playback).

Version 2.1.0.

## Development

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

Android toolchain: JDK 17 + Android SDK (minSdk 24). State persists locally in
SharedPreferences; no account, no server.
