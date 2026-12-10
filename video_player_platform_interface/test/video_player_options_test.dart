// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_extended_platform_interface/video_player_platform_interface.dart';

void main() {
  test('VideoPlayerOptions allowBackgroundPlayback defaults to false', () {
    final options = VideoPlayerOptions();
    expect(options.allowBackgroundPlayback, false);
  });
  test('VideoPlayerOptions mixWithOthers defaults to false', () {
    final options = VideoPlayerOptions();
    expect(options.mixWithOthers, false);
  });
  test('VideoPlayerOptions preventsDisplaySleepDuringVideoPlayback defaults to true', () {
    final options = VideoPlayerOptions();
    expect(options.preventsDisplaySleepDuringVideoPlayback, true);
  });
  test('VideoPlayerOptions backBufferDurationMs defaults to null', () {
    final options = VideoPlayerOptions();
    expect(options.backBufferDurationMs, null);
  });
  test('VideoPlayerOptions backBufferDurationMs stores configured value', () {
    final options = VideoPlayerOptions(backBufferDurationMs: 20000);
    expect(options.backBufferDurationMs, 20000);
  });

  test('VideoPlayerOptions validates nested buffer, network, scrubbing, and quality options', () {
    final valid = VideoPlayerOptions(
      decoderOptions: const VideoDecoderOptions(
        decoderMode: VideoDecoderMode.preferHardware,
        enableDecoderFallback: true,
      ),
      bufferOptions: const VideoBufferOptions(
        streamingBuffer: VideoBufferDurations(
          minBufferMs: 10000,
          maxBufferMs: 20000,
          bufferForPlaybackMs: 1000,
          bufferForPlaybackAfterRebufferMs: 2000,
        ),
        localBuffer: VideoBufferDurations(
          minBufferMs: 1000,
          maxBufferMs: 5000,
          bufferForPlaybackMs: 500,
          bufferForPlaybackAfterRebufferMs: 500,
        ),
        targetBufferBytes: 1024 * 1024,
      ),
      networkOptions: VideoNetworkOptions(
        connectTimeout: Duration(seconds: 5),
        readTimeout: Duration(seconds: 10),
        rtspTimeout: Duration(seconds: 8),
        forceRtspTcp: true,
        minimumLoadableRetryCount: 3,
        initialRetryDelay: Duration(milliseconds: 500),
        maxRetryDelay: Duration(seconds: 4),
        initialBitrateEstimate: 1500000,
      ),
      qualityConstraints: const VideoQualityConstraints(
        maxWidth: 1920,
        maxHeight: 1080,
        maxFrameRate: 60,
        maxVideoBitrate: 5000000,
      ),
      scrubbingParameters: const VideoScrubbingParameters(
        fractionalSeekToleranceBefore: 0.1,
        fractionalSeekToleranceAfter: 0.2,
      ),
    );
    expect(valid.validate, returnsNormally);

    expect(
      () => VideoBufferDurations(
      minBufferMs: 500,
      maxBufferMs: 1000,
      bufferForPlaybackMs: 1000,
      bufferForPlaybackAfterRebufferMs: 500,
      ).validate(),
      throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
    );

    final badNetwork = VideoNetworkOptions(
      initialRetryDelay: Duration(seconds: 5),
      maxRetryDelay: Duration(seconds: 2),
    );
    expect(badNetwork.validate, throwsArgumentError);

    expect(
      () => VideoQualityConstraints(
      forceLowestBitrate: true,
      forceHighestSupportedBitrate: true,
      ).validate(),
      throwsA(anyOf(isA<AssertionError>(), isA<ArgumentError>())),
    );

    expect(
      () => VideoScrubbingParameters(
      fractionalSeekToleranceBefore: 1.5,
      fractionalSeekToleranceAfter: 0.2,
      ).validate(),
      throwsA(anyOf(isA<AssertionError>(), isA<RangeError>())),
    );
  });
}
