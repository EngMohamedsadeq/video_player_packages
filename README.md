# video_player_packages

Customized standalone repository based on:

- `video_player` `2.14.1`
- `video_player_android` `2.13.0`
- `video_player_platform_interface` `6.9.0`

Adds Android (Media3 / ExoPlayer `1.9.2`) support and strongly-typed Dart APIs for:

1. **Audio Equalizer**: Native `android.media.audiofx.Equalizer` lazily allocated on demand and released when disabled, cached device capability detection, `audioSessionId`/control lifecycle handling, and Audio Offload coordination.
2. **Embedded Subtitles**: Track discovery (`label`, `language`, `mimeType`, flags), track selection and disabling, synchronized cue streaming with background PNG bitmap compression (`Cue` spans including Ruby/emphasis/vertical text/multi-row alignment), and a diff-filtered `VideoSubtitleView` widget, leaving external `ClosedCaptionFile` support independent.
3. **Live Streaming & DVR**: Distinguishes standard VOD, live-only, and live-DVR streams, reports live/seekability state, dynamic DVR window bounds, wall-clock drift-corrected `liveOffset`, and sliding-window seek translation.
4. **Media3 Engine Configuration & Runtime Controls**: Hardware/software/auto codec selection & fallback (`VideoDecoderOptions`), independent streaming/local RAM buffering (`VideoBufferOptions`), HTTP/RTSP timeouts & retry policies (`VideoNetworkOptions`), runtime `VideoWakeMode`, `VideoAudioOffloadPreferences`, `handleAudioBecomingNoisy`, `setVideoTrackEnabled`, `VideoScrubbingParameters`, `VideoFrameRateStrategy` (`PlatformView` API 30+), `VideoQualityConstraints` integrated with manual track selection, and `VideoPlaybackCapabilities` detection.

## Using from GitHub in a Flutter App

In your application's `pubspec.yaml`:

```yaml
dependencies:
  video_player:
    git:
      url: https://github.com/<owner>/<repo>.git
      path: video_player
      ref: main

dependency_overrides:
  video_player_platform_interface:
    git:
      url: https://github.com/<owner>/<repo>.git
      path: video_player_platform_interface
      ref: main
```

`video_player` references `../video_player_android` via a relative path inside this repository, so `video_player_android` resolves automatically alongside `video_player`. Overriding `video_player_platform_interface` ensures `video_player_avfoundation` and `video_player_web` resolve against the updated platform interface.

## Local Development

Each package includes `pubspec_overrides.yaml` linking the sibling packages locally. After editing `video_player_android/pigeons/messages.dart`, regenerate bindings from `video_player_android/`:

```sh
flutter pub get
dart run pigeon --input pigeons/messages.dart
```
