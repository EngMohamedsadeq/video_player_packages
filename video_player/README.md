<?code-excerpt path-base="example/lib"?>

# video_player_extended

Independent BSD-licensed fork of Flutter's video_player. Advanced features are Android-specific. Install with `flutter pub add video_player_extended` after publication.

[![pub package](https://img.shields.io/pub/v/video_player_extended.svg)](https://pub.dev/packages/video_player_extended)

A Flutter plugin for iOS, Android and Web for playing back video on a Widget surface.

|             | Android | iOS   | macOS  | Web   |
|-------------|---------|-------|--------|-------|
| **Support** | SDK 24+ | 13.0+ | 10.15+ | Any\* |

![The example app running in iOS](https://github.com/flutter/packages/blob/main/packages/video_player/video_player/doc/demo_ipod.gif?raw=true)

## Setup

### iOS

If you need to access videos using `http` (rather than `https`) URLs, you will need to add
the appropriate `NSAppTransportSecurity` permissions to your app's _Info.plist_ file, located
in `<project root>/ios/Runner/Info.plist`. See
[Apple's documentation](https://developer.apple.com/documentation/bundleresources/information_property_list/nsapptransportsecurity)
to determine the right combination of entries for your use case and supported iOS versions.

### Android

If you are using network-based videos, ensure that the following permission is present in your
Android Manifest file, located in `<project root>/android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
```

### macOS

If you are using network-based videos, you will need to [add the
`com.apple.security.network.client`
entitlement](https://flutter.dev/to/macos-entitlements)

### Web

> The Web platform does **not** support `dart:io`, so avoid using the `VideoPlayerController.file` constructor for the plugin. Using the constructor attempts to create a `VideoPlayerController.file` that will throw an `UnimplementedError`.

\* Different web browsers may have different video-playback capabilities (supported formats, autoplay...). Check [package:video_player_web](https://pub.dev/packages/video_player_web) for more web-specific information.

The `VideoPlayerOptions.mixWithOthers` option can't be implemented in web, at least at the moment. If you use this option in web it will be silently ignored.

## Supported Formats

- On iOS and macOS, the backing player is [AVPlayer](https://developer.apple.com/documentation/avfoundation/avplayer).
  The supported formats vary depending on the version of iOS, [AVURLAsset](https://developer.apple.com/documentation/avfoundation/avurlasset) class
  has [audiovisualTypes](https://developer.apple.com/documentation/avfoundation/avurlasset/1386800-audiovisualtypes?language=objc) that you can query for supported av formats.
- On Android, the backing player is [ExoPlayer](https://google.github.io/ExoPlayer/),
  please refer [here](https://google.github.io/ExoPlayer/supported-formats.html) for list of supported formats.
- On Web, available formats depend on your users' browsers (vendor and version). Check [package:video_player_web](https://pub.dev/packages/video_player_web) for more specific information.

## Example

<?code-excerpt "basic.dart (basic-example)"?>
```dart
import 'package:flutter/material.dart';
import 'package:video_player_extended/video_player_extended.dart';

void main() => runApp(const VideoApp());

/// Stateful widget to fetch and then display video content.
class VideoApp extends StatefulWidget {
  const VideoApp({super.key});

  @override
  _VideoAppState createState() => _VideoAppState();
}

class _VideoAppState extends State<VideoApp> {
  late VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller =
        VideoPlayerController.networkUrl(
            Uri.parse('https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4'),
          )
          ..initialize().then((_) {
            // Ensure the first frame is shown after the video is initialized, even before the play button has been pressed.
            setState(() {});
          });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Video Demo',
      home: Scaffold(
        body: Center(
          child: _controller.value.isInitialized
              ? AspectRatio(
                  aspectRatio: _controller.value.aspectRatio,
                  child: VideoPlayer(_controller),
                )
              : Container(),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () {
            setState(() {
              _controller.value.isPlaying ? _controller.pause() : _controller.play();
            });
          },
          child: Icon(_controller.value.isPlaying ? Icons.pause : Icons.play_arrow),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}

```

## Usage

The following section contains usage information that goes beyond what is included in the
documentation in order to give a more elaborate overview of the API.

This is not complete as of now. You can contribute to this section by [opening a pull request](https://github.com/flutter/packages/pulls).

### Playback speed

You can set the playback speed on your `_controller` (instance of `VideoPlayerController`) by
calling `_controller.setPlaybackSpeed`. `setPlaybackSpeed` takes a `double` speed value indicating
the rate of playback for your video.
For example, when given a value of `2.0`, your video will play at 2x the regular playback speed
and so on.

To learn about playback speed limitations, see the [`setPlaybackSpeed` method documentation](https://pub.dev/documentation/video_player_extended/latest/video_player/VideoPlayerController/setPlaybackSpeed.html).

Furthermore, see the example app for an example playback speed implementation.

### Video view type

You can set the video view type of your controller (instance of `VideoPlayerController`) during its creation by passing the `videoViewType` argument.  
If set to `VideoViewType.platformView`, platform views will be used instead of texture view on supported platforms.

The relative performance of the different view types may vary by platform, and on some platforms the use of platform views may have correctness issues in certain circumstances due to limitations of Flutter's platform view system.

### Audio Equalizer (Android)

Check platform support with `controller.isEqualizerSupportAvailable()`, then load or mutate equalizer settings (the native Android `Equalizer` effect is allocated lazily only when inspected or enabled, and released immediately when disabled):

```dart
if (controller.isEqualizerSupportAvailable()) {
  final eq = await controller.getEqualizerState();
  if (eq.isAvailable) {
    await controller.setEqualizerEnabled(true);
    if (eq.presets.isNotEmpty) {
      await controller.setEqualizerPreset(eq.presets.first.index);
    }
    // Or adjust an individual band in millibels:
    await controller.setEqualizerBandLevel(0, 300); // +3.0 dB
  }
}
```

### Engine Configuration & Runtime Controls (Android Media3)

Some Media3 options apply only when creating the `VideoPlayerController` (`VideoPlayerOptions`), while others can also be updated at runtime:

- **Creation-time options (`VideoPlayerOptions`)**:
  - `decoderOptions` (`VideoDecoderOptions`): `auto`, `preferHardware`, `preferSoftware`, `hardwareOnly`, `softwareOnly`, and `enableDecoderFallback`. Note: No external FFmpeg/AV1 extension decoders are bundled; `softwareOnly` can fail on DRM or hardware-only formats.
  - `bufferOptions` (`VideoBufferOptions`): separate RAM thresholds for `streamingBuffer` vs `localBuffer` (`VideoBufferDurations`), `targetBufferBytes`, `prioritizeTimeOverSizeThresholdsForStreaming`, `prioritizeTimeOverSizeThresholdsForLocalPlayback`, `backBufferDurationMs`, and `retainBackBufferFromKeyframe`.
  - `networkOptions` (`VideoNetworkOptions`): `connectTimeout`, `readTimeout`, `rtspTimeout`, `forceRtspTcp`, `minimumLoadableRetryCount`, `initialRetryDelay`, `maxRetryDelay`, and `initialBitrateEstimate`.
- **Creation-time + runtime controls (`VideoPlayerController`)**:
  - `setWakeMode(VideoWakeMode)` (`none`, `local`, `network`; uses `WAKE_LOCK` permission).
  - `setAudioOffloadPreferences(VideoAudioOffloadPreferences)` (Android 10+ / API 29+; `enabled` pauses offload while Equalizer is active and restores it on disable, while `required` blocks enabling the Equalizer).
  - `setHandleAudioBecomingNoisy(bool)`.
  - `setScrubbingModeEnabled(bool)` and `setScrubbingModeParameters(VideoScrubbingParameters)`, plus `VideoProgressIndicator(..., enableScrubbingMode: true)`.
  - `setVideoChangeFrameRateStrategy(VideoFrameRateStrategy)` (effective only on `VideoViewType.platformView` on Android 11+ / API 30+).
  - `setVideoTrackEnabled(bool)` (disables/re-enables video decoding while keeping audio active).
  - `setQualityConstraints(VideoQualityConstraints)` & `clearQualityConstraints()` (filters adaptive variants on HLS/DASH/SmoothStreaming or multi-track containers; single-track progressive files ignore caps when `exceedVideoConstraintsIfNecessary` is true).
- **Runtime capability detection**:
  - `controller.isPlaybackControlSupportAvailable()` and `await controller.getPlaybackCapabilities()` (`controller.value.playbackCapabilities`).

```dart
final controller = VideoPlayerController.networkUrl(
  Uri.parse('https://example.com/stream.m3u8'),
  viewType: VideoViewType.platformView,
  videoPlayerOptions: VideoPlayerOptions(
    decoderOptions: const VideoDecoderOptions(
      decoderMode: VideoDecoderMode.preferHardware,
      enableDecoderFallback: true,
    ),
    bufferOptions: const VideoBufferOptions(
      streamingBuffer: VideoBufferDurations(
        minBufferMs: 15000,
        maxBufferMs: 45000,
        bufferForPlaybackMs: 1500,
        bufferForPlaybackAfterRebufferMs: 3000,
      ),
    ),
    networkOptions: const VideoNetworkOptions(
      connectTimeout: Duration(seconds: 8),
      readTimeout: Duration(seconds: 12),
      minimumLoadableRetryCount: 4,
    ),
    qualityConstraints: const VideoQualityConstraints(
      maxWidth: 1280,
      maxHeight: 720,
      maxVideoBitrate: 3000000,
    ),
  ),
);
```

### Embedded Subtitles (Android)

Discover and select embedded subtitle tracks (including text formats and bitmap formats such as PGS, DVB, and VobSub), while keeping external `closedCaptionFile` / `ClosedCaption` support independent:

```dart
if (controller.isSubtitleTrackSupportAvailable()) {
  final tracks = await controller.getSubtitleTracks();
  if (tracks.isNotEmpty) {
    await controller.selectSubtitleTrack(tracks.first);
  }
  // Disable embedded subtitles:
  // await controller.disableSubtitleTracks();
}
```

Render synchronized cues (with inline styling spans, positioning, and bitmap overlays) using `VideoSubtitleView`:

```dart
Stack(
  children: <Widget>[
    VideoPlayer(controller),
    VideoSubtitleView(controller),
  ],
)
```

### Live Streaming & DVR (Android)

Inspect live stream classification, seekability, and dynamic DVR bounds via `controller.value.playbackWindow` (or `controller.value.streamType`, `isLive`, `isDvrSupported`, `isSeekable`, `canSeekToLive`, `dvrRange`, `liveOffset`):

```dart
final window = controller.value.playbackWindow;
switch (window.streamType) {
  case VideoStreamType.standard:
    // Regular on-demand video.
    break;
  case VideoStreamType.live:
    // Live stream without DVR seeking.
    break;
  case VideoStreamType.liveDvr:
    // Live stream with seekable DVR window (0 .. window.duration).
    final origin = controller.value.playbackWindow;
    await controller.seekInPlaybackWindow(
      const Duration(seconds: 30),
      origin: origin,
    );
    if (controller.value.canSeekToLive) {
      await controller.seekToLivePosition();
    }
    break;
  case VideoStreamType.unknown:
    break;
}
```

## Frame extraction (Android)

The Android implementation provides frame extraction. Check support with the controller before requesting a frame; see `example/lib/frame_extraction_main.dart` for working usage.
