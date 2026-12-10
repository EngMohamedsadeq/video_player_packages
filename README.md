# video_player_extended

Independent BSD-licensed fork of Flutter's [video_player](https://pub.dev/packages/video_player) ecosystem, based on video_player 2.14.1, video_player_android 2.13.0 and video_player_platform_interface 6.9.0.

## Features

Android (Media3 / ExoPlayer 1.9.2) adds frame extraction, audio equalizer, embedded subtitles, live/DVR playback, decoder/buffer/network options and runtime playback controls. Standard playback on Apple and Web is provided by adapted upstream implementations; advanced Android features are not available on those platforms.

## Installation (after publication)

```yaml
dependencies:
  video_player_extended: ^1.0.0
```

```dart
import 'package:video_player_extended/video_player_extended.dart';
```

See [API usage](video_player/README.md).

## Development and release

The five packages use local sibling dependency overrides for development. Publish the platform interface first, followed by Android, AVFoundation and Web, then the main package. Do not publish before analysis, tests and platform builds pass. Each package retains upstream LICENSE and AUTHORS.
