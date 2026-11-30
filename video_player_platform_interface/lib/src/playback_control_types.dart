// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Strategy used when selecting media codecs for decoding on the native player.
enum VideoDecoderMode {
  /// Uses the platform's default decoder selection order.
  auto,

  /// Prioritizes hardware-accelerated decoders while retaining software fallback.
  preferHardware,

  /// Prioritizes software-only decoders while retaining hardware fallback.
  preferSoftware,

  /// Restricts codec selection strictly to hardware-accelerated decoders.
  hardwareOnly,

  /// Restricts codec selection strictly to software-only decoders.
  softwareOnly,
}

/// Decoder configuration applied when the native player instance is created.
@immutable
class VideoDecoderOptions {
  /// Constructs a [VideoDecoderOptions].
  const VideoDecoderOptions({
    this.decoderMode = VideoDecoderMode.auto,
    this.enableDecoderFallback = false,
  });

  /// Codec selection strategy applied at player creation time.
  final VideoDecoderMode decoderMode;

  /// Whether Media3 may fall back to another decoder if initializing or using
  /// the primary decoder fails.
  final bool enableDecoderFallback;

  /// Validates this configuration.
  void validate() {}

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoDecoderOptions &&
            runtimeType == other.runtimeType &&
            decoderMode == other.decoderMode &&
            enableDecoderFallback == other.enableDecoderFallback;
  }

  @override
  int get hashCode => Object.hash(decoderMode, enableDecoderFallback);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoDecoderOptions')}('
      'decoderMode: $decoderMode, '
      'enableDecoderFallback: $enableDecoderFallback)';
}

/// Audio offload policy for reducing CPU/battery use on supported Android audio
/// pipelines (API 29+).
enum VideoAudioOffloadMode {
  /// Disables audio offload. Native audio effects such as the equalizer work
  /// without interference.
  disabled,

  /// Enables audio offload when supported by the device and active format.
  ///
  /// When the audio equalizer is enabled while this mode is active, offload is
  /// temporarily suspended so audio effect processing applies accurately, then
  /// restored when the equalizer is disabled.
  enabled,

  /// Requires audio offload and rejects disabling offload for audio effects.
  ///
  /// Playback of incompatible formats or enabling the equalizer fails rather
  /// than silently falling back to non-offloaded playback.
  required,
}

/// Preferences controlling Media3 audio offload behavior.
@immutable
class VideoAudioOffloadPreferences {
  /// Constructs a [VideoAudioOffloadPreferences].
  const VideoAudioOffloadPreferences({
    this.mode = VideoAudioOffloadMode.disabled,
    this.isGaplessSupportRequired = false,
    this.isSpeedChangeSupportRequired = false,
  });

  /// Requested audio offload mode.
  final VideoAudioOffloadMode mode;

  /// Whether offload may only be used if gapless playback is supported.
  final bool isGaplessSupportRequired;

  /// Whether offload may only be used if playback speed changes are supported.
  final bool isSpeedChangeSupportRequired;

  /// Validates these preferences.
  void validate() {}

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoAudioOffloadPreferences &&
            runtimeType == other.runtimeType &&
            mode == other.mode &&
            isGaplessSupportRequired == other.isGaplessSupportRequired &&
            isSpeedChangeSupportRequired == other.isSpeedChangeSupportRequired;
  }

  @override
  int get hashCode =>
      Object.hash(mode, isGaplessSupportRequired, isSpeedChangeSupportRequired);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoAudioOffloadPreferences')}('
      'mode: $mode, '
      'isGaplessSupportRequired: $isGaplessSupportRequired, '
      'isSpeedChangeSupportRequired: $isSpeedChangeSupportRequired)';
}

/// Wake lock mode managed by ExoPlayer during playback or loading.
enum VideoWakeMode {
  /// Holds no wake or Wi-Fi locks.
  none,

  /// Holds a partial CPU wake lock (`WAKE_MODE_LOCAL`) during playback/loading.
  local,

  /// Holds both CPU wake lock and Wi-Fi lock (`WAKE_MODE_NETWORK`).
  network,
}

/// Frame rate switching behavior when matching display refresh rate to video
/// frame rate.
///
/// On Android, this only takes effect on `PlatformView` (`SurfaceView`) running
/// on Android 11 (API 30) or higher.
enum VideoFrameRateStrategy {
  /// Never alters the display frame rate.
  off,

  /// Requests display frame rate matching only when the switch is seamless.
  onlyIfSeamless,
}

/// Fine-grained Media3 scrubbing optimization settings active while scrubbing
/// mode is enabled.
@immutable
class VideoScrubbingParameters {
  /// Constructs a [VideoScrubbingParameters].
  const VideoScrubbingParameters({
    this.disableAudioTrack = true,
    this.disableMetadataTrack = true,
    this.fractionalSeekToleranceBefore,
    this.fractionalSeekToleranceAfter,
    this.shouldIncreaseCodecOperatingRate = true,
    this.allowSkippingMediaCodecFlush = true,
    this.allowSkippingKeyFrameReset = true,
    this.shouldEnableDynamicScheduling = true,
    this.useDecodeOnlyFlag = true,
  }) : assert(
         (fractionalSeekToleranceBefore == null) ==
             (fractionalSeekToleranceAfter == null),
         'fractionalSeekToleranceBefore and fractionalSeekToleranceAfter must both be provided or both omitted',
       ),
       assert(
         fractionalSeekToleranceBefore == null ||
             (fractionalSeekToleranceBefore >= 0.0 &&
                 fractionalSeekToleranceBefore <= 1.0),
         'fractionalSeekToleranceBefore must be within [0.0, 1.0]',
       ),
       assert(
         fractionalSeekToleranceAfter == null ||
             (fractionalSeekToleranceAfter >= 0.0 &&
                 fractionalSeekToleranceAfter <= 1.0),
         'fractionalSeekToleranceAfter must be within [0.0, 1.0]',
       );

  /// Whether audio track decoding is disabled while scrubbing.
  final bool disableAudioTrack;

  /// Whether timed metadata track decoding is disabled while scrubbing.
  final bool disableMetadataTrack;

  /// Optional fractional keyframe seek tolerance before target in `[0.0, 1.0]`.
  final double? fractionalSeekToleranceBefore;

  /// Optional fractional keyframe seek tolerance after target in `[0.0, 1.0]`.
  final double? fractionalSeekToleranceAfter;

  /// Whether ExoPlayer increases the video codec operating rate during scrubs.
  final bool shouldIncreaseCodecOperatingRate;

  /// Whether ExoPlayer may skip flushing MediaCodec when seeking cleanly.
  final bool allowSkippingMediaCodecFlush;

  /// Whether ExoPlayer may skip resetting to keyframe boundaries when possible.
  final bool allowSkippingKeyFrameReset;

  /// Whether dynamic scheduling is enabled for faster scrubbing updates.
  final bool shouldEnableDynamicScheduling;

  /// Whether intermediate frames may use MediaCodec's decode-only flag.
  final bool useDecodeOnlyFlag;

  /// Validates ranges in both debug and release builds.
  void validate() {
    if ((fractionalSeekToleranceBefore == null) !=
        (fractionalSeekToleranceAfter == null)) {
      throw ArgumentError(
        'fractionalSeekToleranceBefore and fractionalSeekToleranceAfter must '
        'either both be null or both be provided.',
      );
    }
    if (fractionalSeekToleranceBefore != null &&
        (fractionalSeekToleranceBefore! < 0.0 ||
            fractionalSeekToleranceBefore! > 1.0 ||
            fractionalSeekToleranceBefore!.isNaN)) {
      throw RangeError.range(
        fractionalSeekToleranceBefore!,
        0,
        1,
        'fractionalSeekToleranceBefore',
      );
    }
    if (fractionalSeekToleranceAfter != null &&
        (fractionalSeekToleranceAfter! < 0.0 ||
            fractionalSeekToleranceAfter! > 1.0 ||
            fractionalSeekToleranceAfter!.isNaN)) {
      throw RangeError.range(
        fractionalSeekToleranceAfter!,
        0,
        1,
        'fractionalSeekToleranceAfter',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoScrubbingParameters &&
            runtimeType == other.runtimeType &&
            disableAudioTrack == other.disableAudioTrack &&
            disableMetadataTrack == other.disableMetadataTrack &&
            fractionalSeekToleranceBefore ==
                other.fractionalSeekToleranceBefore &&
            fractionalSeekToleranceAfter ==
                other.fractionalSeekToleranceAfter &&
            shouldIncreaseCodecOperatingRate ==
                other.shouldIncreaseCodecOperatingRate &&
            allowSkippingMediaCodecFlush ==
                other.allowSkippingMediaCodecFlush &&
            allowSkippingKeyFrameReset == other.allowSkippingKeyFrameReset &&
            shouldEnableDynamicScheduling ==
                other.shouldEnableDynamicScheduling &&
            useDecodeOnlyFlag == other.useDecodeOnlyFlag;
  }

  @override
  int get hashCode => Object.hash(
    disableAudioTrack,
    disableMetadataTrack,
    fractionalSeekToleranceBefore,
    fractionalSeekToleranceAfter,
    shouldIncreaseCodecOperatingRate,
    allowSkippingMediaCodecFlush,
    allowSkippingKeyFrameReset,
    shouldEnableDynamicScheduling,
    useDecodeOnlyFlag,
  );
}

/// Duration thresholds used to configure ExoPlayer's `DefaultLoadControl`
/// RAM buffer behavior for either streaming or local playback.
@immutable
class VideoBufferDurations {
  /// Constructs a [VideoBufferDurations].
  const VideoBufferDurations({
    required this.minBufferMs,
    required this.maxBufferMs,
    required this.bufferForPlaybackMs,
    required this.bufferForPlaybackAfterRebufferMs,
  }) : assert(bufferForPlaybackMs >= 0),
       assert(bufferForPlaybackAfterRebufferMs >= 0),
       assert(minBufferMs >= bufferForPlaybackMs),
       assert(minBufferMs >= bufferForPlaybackAfterRebufferMs),
       assert(maxBufferMs >= minBufferMs);

  /// Minimum buffered media duration Media3 attempts to maintain, in ms.
  final int minBufferMs;

  /// Maximum buffered media duration Media3 buffers ahead, in ms.
  final int maxBufferMs;

  /// Minimum buffered duration required to start playback, in ms.
  final int bufferForPlaybackMs;

  /// Minimum buffered duration required to resume after a rebuffer, in ms.
  final int bufferForPlaybackAfterRebufferMs;

  /// Validates Media3 `DefaultLoadControl` buffer invariants in all build modes.
  void validate([String scope = 'buffer']) {
    if (bufferForPlaybackMs < 0) {
      throw ArgumentError.value(
        bufferForPlaybackMs,
        '$scope.bufferForPlaybackMs',
        'Must be zero or greater.',
      );
    }
    if (bufferForPlaybackAfterRebufferMs < 0) {
      throw ArgumentError.value(
        bufferForPlaybackAfterRebufferMs,
        '$scope.bufferForPlaybackAfterRebufferMs',
        'Must be zero or greater.',
      );
    }
    if (minBufferMs < bufferForPlaybackMs) {
      throw ArgumentError(
        '$scope.minBufferMs ($minBufferMs) must be >= bufferForPlaybackMs ($bufferForPlaybackMs).',
      );
    }
    if (minBufferMs < bufferForPlaybackAfterRebufferMs) {
      throw ArgumentError(
        '$scope.minBufferMs ($minBufferMs) must be >= bufferForPlaybackAfterRebufferMs ($bufferForPlaybackAfterRebufferMs).',
      );
    }
    if (maxBufferMs < minBufferMs) {
      throw ArgumentError(
        '$scope.maxBufferMs ($maxBufferMs) must be >= minBufferMs ($minBufferMs).',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoBufferDurations &&
            runtimeType == other.runtimeType &&
            minBufferMs == other.minBufferMs &&
            maxBufferMs == other.maxBufferMs &&
            bufferForPlaybackMs == other.bufferForPlaybackMs &&
            bufferForPlaybackAfterRebufferMs ==
                other.bufferForPlaybackAfterRebufferMs;
  }

  @override
  int get hashCode => Object.hash(
    minBufferMs,
    maxBufferMs,
    bufferForPlaybackMs,
    bufferForPlaybackAfterRebufferMs,
  );
}

/// RAM buffering options applied when creating an ExoPlayer `DefaultLoadControl`.
@immutable
class VideoBufferOptions {
  /// Constructs a [VideoBufferOptions].
  const VideoBufferOptions({
    this.streamingBuffer,
    this.localBuffer,
    this.targetBufferBytes,
    this.prioritizeTimeOverSizeThresholdsForStreaming,
    this.prioritizeTimeOverSizeThresholdsForLocalPlayback,
    this.backBufferDurationMs,
    this.retainBackBufferFromKeyframe,
  }) : assert(targetBufferBytes == null || targetBufferBytes > 0),
       assert(backBufferDurationMs == null || backBufferDurationMs >= 0);

  /// Buffer duration thresholds for network/streaming sources.
  final VideoBufferDurations? streamingBuffer;

  /// Buffer duration thresholds for local (`file://`, `asset:///`, `content://`)
  /// sources.
  final VideoBufferDurations? localBuffer;

  /// Optional hard cap on buffered sample bytes in RAM (`> 0`).
  final int? targetBufferBytes;

  /// Whether streaming buffering prioritizes time thresholds over byte targets.
  final bool? prioritizeTimeOverSizeThresholdsForStreaming;

  /// Whether local playback buffering prioritizes time thresholds over byte
  /// targets.
  final bool? prioritizeTimeOverSizeThresholdsForLocalPlayback;

  /// Duration in milliseconds of played media retained behind current position.
  final int? backBufferDurationMs;

  /// Whether back buffer retention aligns to keyframes.
  final bool? retainBackBufferFromKeyframe;

  /// Validates buffer options in all build modes.
  void validate() {
    streamingBuffer?.validate('streamingBuffer');
    localBuffer?.validate('localBuffer');
    if (targetBufferBytes != null && targetBufferBytes! <= 0) {
      throw ArgumentError.value(
        targetBufferBytes,
        'targetBufferBytes',
        'Must be greater than zero when specified.',
      );
    }
    if (backBufferDurationMs != null && backBufferDurationMs! < 0) {
      throw ArgumentError.value(
        backBufferDurationMs,
        'backBufferDurationMs',
        'Must be zero or greater.',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoBufferOptions &&
            runtimeType == other.runtimeType &&
            streamingBuffer == other.streamingBuffer &&
            localBuffer == other.localBuffer &&
            targetBufferBytes == other.targetBufferBytes &&
            prioritizeTimeOverSizeThresholdsForStreaming ==
                other.prioritizeTimeOverSizeThresholdsForStreaming &&
            prioritizeTimeOverSizeThresholdsForLocalPlayback ==
                other.prioritizeTimeOverSizeThresholdsForLocalPlayback &&
            backBufferDurationMs == other.backBufferDurationMs &&
            retainBackBufferFromKeyframe == other.retainBackBufferFromKeyframe;
  }

  @override
  int get hashCode => Object.hash(
    streamingBuffer,
    localBuffer,
    targetBufferBytes,
    prioritizeTimeOverSizeThresholdsForStreaming,
    prioritizeTimeOverSizeThresholdsForLocalPlayback,
    backBufferDurationMs,
    retainBackBufferFromKeyframe,
  );
}

/// Network timeouts, RTSP transport flags, load retry policy, and initial
/// bandwidth estimation applied when creating the player.
@immutable
class VideoNetworkOptions {
  /// Constructs a [VideoNetworkOptions].
  const VideoNetworkOptions({
    this.connectTimeout,
    this.readTimeout,
    this.rtspTimeout,
    this.forceRtspTcp = false,
    this.minimumLoadableRetryCount,
    this.initialRetryDelay,
    this.maxRetryDelay,
    this.initialBitrateEstimate,
  }) : assert(
         minimumLoadableRetryCount == null || minimumLoadableRetryCount >= 0,
       ),
       assert(
         initialBitrateEstimate == null || initialBitrateEstimate > 0,
       );

  static const int _maxInt32 = 0x7fffffff;

  /// HTTP connection timeout (`> Duration.zero`).
  final Duration? connectTimeout;

  /// HTTP socket read timeout (`> Duration.zero`).
  final Duration? readTimeout;

  /// RTSP connection/response timeout (`> Duration.zero`).
  final Duration? rtspTimeout;

  /// Whether RTSP media streams are forced over TCP instead of UDP RTP.
  final bool forceRtspTcp;

  /// Minimum number of load retries before failing (`>= 0`).
  ///
  /// When `null`, Media3 defaults apply (`3` normal, `6` progressive live).
  final int? minimumLoadableRetryCount;

  /// Base delay before retrying a retriable load error (`>= Duration.zero`).
  final Duration? initialRetryDelay;

  /// Maximum backoff cap between load retries (`>= initialRetryDelay`).
  final Duration? maxRetryDelay;

  /// Optional initial bandwidth estimate in bits per second (`> 0`) used by
  /// `DefaultBandwidthMeter` before measured throughput stabilizes.
  final int? initialBitrateEstimate;

  /// Validates all network timeout and retry bounds in debug and release builds.
  void validate() {
    _validatePositiveTimeout(connectTimeout, 'connectTimeout');
    _validatePositiveTimeout(readTimeout, 'readTimeout');
    if (rtspTimeout != null && rtspTimeout! <= Duration.zero) {
      throw ArgumentError.value(
        rtspTimeout,
        'rtspTimeout',
        'Must be greater than Duration.zero.',
      );
    }
    if (minimumLoadableRetryCount != null && minimumLoadableRetryCount! < 0) {
      throw ArgumentError.value(
        minimumLoadableRetryCount,
        'minimumLoadableRetryCount',
        'Must be zero or greater.',
      );
    }
    if (initialRetryDelay != null && initialRetryDelay! < Duration.zero) {
      throw ArgumentError.value(
        initialRetryDelay,
        'initialRetryDelay',
        'Must be zero or greater.',
      );
    }
    if (maxRetryDelay != null && maxRetryDelay! < Duration.zero) {
      throw ArgumentError.value(
        maxRetryDelay,
        'maxRetryDelay',
        'Must be zero or greater.',
      );
    }
    if (initialRetryDelay != null &&
        maxRetryDelay != null &&
        maxRetryDelay! < initialRetryDelay!) {
      throw ArgumentError(
        'maxRetryDelay ($maxRetryDelay) must be >= initialRetryDelay ($initialRetryDelay).',
      );
    }
    if (initialBitrateEstimate != null && initialBitrateEstimate! <= 0) {
      throw ArgumentError.value(
        initialBitrateEstimate,
        'initialBitrateEstimate',
        'Must be greater than zero.',
      );
    }
  }

  static void _validatePositiveTimeout(Duration? value, String name) {
    if (value == null) {
      return;
    }
    if (value <= Duration.zero || value.inMilliseconds > _maxInt32) {
      throw ArgumentError.value(
        value,
        name,
        'Must be between 1ms and 2147483647ms.',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoNetworkOptions &&
            runtimeType == other.runtimeType &&
            connectTimeout == other.connectTimeout &&
            readTimeout == other.readTimeout &&
            rtspTimeout == other.rtspTimeout &&
            forceRtspTcp == other.forceRtspTcp &&
            minimumLoadableRetryCount == other.minimumLoadableRetryCount &&
            initialRetryDelay == other.initialRetryDelay &&
            maxRetryDelay == other.maxRetryDelay &&
            initialBitrateEstimate == other.initialBitrateEstimate;
  }

  @override
  int get hashCode => Object.hash(
    connectTimeout,
    readTimeout,
    rtspTimeout,
    forceRtspTcp,
    minimumLoadableRetryCount,
    initialRetryDelay,
    maxRetryDelay,
    initialBitrateEstimate,
  );
}

/// Adaptive track selection constraints applied dynamically through Media3's
/// `TrackSelectionParameters`.
///
/// Note: Bitrate, resolution, and frame-rate constraints filter adaptive
/// multi-variant streams (HLS, DASH, SmoothStreaming) or containers with multiple
/// tracks. On single-track progressive files (e.g. single MP4), bitrate and size
/// caps do not reduce bandwidth consumption when
/// [exceedVideoConstraintsIfNecessary] is `true`.
@immutable
class VideoQualityConstraints {
  /// Constructs a [VideoQualityConstraints].
  const VideoQualityConstraints({
    this.maxWidth,
    this.maxHeight,
    this.minWidth,
    this.minHeight,
    this.maxFrameRate,
    this.minFrameRate,
    this.maxVideoBitrate,
    this.minVideoBitrate,
    this.maxAudioBitrate,
    this.maxAudioChannelCount,
    this.forceLowestBitrate = false,
    this.forceHighestSupportedBitrate = false,
    this.preferredVideoMimeTypes = const <String>[],
    this.preferredAudioMimeTypes = const <String>[],
    this.exceedVideoConstraintsIfNecessary = true,
  }) : assert(maxWidth == null || maxWidth > 0),
       assert(maxHeight == null || maxHeight > 0),
       assert(minWidth == null || minWidth >= 0),
       assert(minHeight == null || minHeight >= 0),
       assert(maxFrameRate == null || maxFrameRate > 0),
       assert(minFrameRate == null || minFrameRate >= 0),
       assert(maxVideoBitrate == null || maxVideoBitrate > 0),
       assert(minVideoBitrate == null || minVideoBitrate >= 0),
       assert(maxAudioBitrate == null || maxAudioBitrate > 0),
       assert(maxAudioChannelCount == null || maxAudioChannelCount > 0),
       assert(
         !(forceLowestBitrate && forceHighestSupportedBitrate),
         'forceLowestBitrate and forceHighestSupportedBitrate cannot both be true',
       );

  /// Unconstrained adaptive selection defaults.
  const VideoQualityConstraints.unconstrained()
    : maxWidth = null,
      maxHeight = null,
      minWidth = null,
      minHeight = null,
      maxFrameRate = null,
      minFrameRate = null,
      maxVideoBitrate = null,
      minVideoBitrate = null,
      maxAudioBitrate = null,
      maxAudioChannelCount = null,
      forceLowestBitrate = false,
      forceHighestSupportedBitrate = false,
      preferredVideoMimeTypes = const <String>[],
      preferredAudioMimeTypes = const <String>[],
      exceedVideoConstraintsIfNecessary = true;

  /// Maximum allowed video width in pixels (`> 0`).
  final int? maxWidth;

  /// Maximum allowed video height in pixels (`> 0`).
  final int? maxHeight;

  /// Minimum preferred video width in pixels (`>= 0`).
  final int? minWidth;

  /// Minimum preferred video height in pixels (`>= 0`).
  final int? minHeight;

  /// Maximum allowed video frame rate in frames per second (`> 0`).
  final int? maxFrameRate;

  /// Minimum preferred video frame rate in frames per second (`>= 0`).
  final int? minFrameRate;

  /// Maximum video bitrate in bits per second (`> 0`).
  final int? maxVideoBitrate;

  /// Minimum video bitrate in bits per second (`>= 0`).
  final int? minVideoBitrate;

  /// Maximum audio bitrate in bits per second (`> 0`).
  final int? maxAudioBitrate;

  /// Maximum audio channel count (`> 0`).
  final int? maxAudioChannelCount;

  /// Forces the lowest available bitrate variant across adaptive tracks.
  final bool forceLowestBitrate;

  /// Forces the highest supported bitrate variant across adaptive tracks.
  final bool forceHighestSupportedBitrate;

  /// Ordered list of preferred video MIME types (e.g. `['video/av01', 'video/hevc']`).
  final List<String> preferredVideoMimeTypes;

  /// Ordered list of preferred audio MIME types (e.g. `['audio/eac3', 'audio/mp4a-latm']`).
  final List<String> preferredAudioMimeTypes;

  /// Whether ExoPlayer may play a track exceeding video constraints if no
  /// within-constraint video track is playable.
  final bool exceedVideoConstraintsIfNecessary;

  /// Validates constraint bounds and consistency in all build modes.
  void validate() {
    if (maxWidth != null && maxWidth! <= 0) {
      throw ArgumentError.value(maxWidth, 'maxWidth', 'Must be > 0.');
    }
    if (maxHeight != null && maxHeight! <= 0) {
      throw ArgumentError.value(maxHeight, 'maxHeight', 'Must be > 0.');
    }
    if (minWidth != null && minWidth! < 0) {
      throw ArgumentError.value(minWidth, 'minWidth', 'Must be >= 0.');
    }
    if (minHeight != null && minHeight! < 0) {
      throw ArgumentError.value(minHeight, 'minHeight', 'Must be >= 0.');
    }
    if (minWidth != null && maxWidth != null && minWidth! > maxWidth!) {
      throw ArgumentError('minWidth ($minWidth) must be <= maxWidth ($maxWidth).');
    }
    if (minHeight != null && maxHeight != null && minHeight! > maxHeight!) {
      throw ArgumentError('minHeight ($minHeight) must be <= maxHeight ($maxHeight).');
    }
    if (maxFrameRate != null && maxFrameRate! <= 0) {
      throw ArgumentError.value(maxFrameRate, 'maxFrameRate', 'Must be > 0.');
    }
    if (minFrameRate != null && minFrameRate! < 0) {
      throw ArgumentError.value(minFrameRate, 'minFrameRate', 'Must be >= 0.');
    }
    if (minFrameRate != null &&
        maxFrameRate != null &&
        minFrameRate! > maxFrameRate!) {
      throw ArgumentError(
        'minFrameRate ($minFrameRate) must be <= maxFrameRate ($maxFrameRate).',
      );
    }
    if (maxVideoBitrate != null && maxVideoBitrate! <= 0) {
      throw ArgumentError.value(maxVideoBitrate, 'maxVideoBitrate', 'Must be > 0.');
    }
    if (minVideoBitrate != null && minVideoBitrate! < 0) {
      throw ArgumentError.value(minVideoBitrate, 'minVideoBitrate', 'Must be >= 0.');
    }
    if (minVideoBitrate != null &&
        maxVideoBitrate != null &&
        minVideoBitrate! > maxVideoBitrate!) {
      throw ArgumentError(
        'minVideoBitrate ($minVideoBitrate) must be <= maxVideoBitrate ($maxVideoBitrate).',
      );
    }
    if (maxAudioBitrate != null && maxAudioBitrate! <= 0) {
      throw ArgumentError.value(maxAudioBitrate, 'maxAudioBitrate', 'Must be > 0.');
    }
    if (maxAudioChannelCount != null && maxAudioChannelCount! <= 0) {
      throw ArgumentError.value(
        maxAudioChannelCount,
        'maxAudioChannelCount',
        'Must be > 0.',
      );
    }
    if (forceLowestBitrate && forceHighestSupportedBitrate) {
      throw ArgumentError(
        'forceLowestBitrate and forceHighestSupportedBitrate cannot both be true.',
      );
    }
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoQualityConstraints &&
            runtimeType == other.runtimeType &&
            maxWidth == other.maxWidth &&
            maxHeight == other.maxHeight &&
            minWidth == other.minWidth &&
            minHeight == other.minHeight &&
            maxFrameRate == other.maxFrameRate &&
            minFrameRate == other.minFrameRate &&
            maxVideoBitrate == other.maxVideoBitrate &&
            minVideoBitrate == other.minVideoBitrate &&
            maxAudioBitrate == other.maxAudioBitrate &&
            maxAudioChannelCount == other.maxAudioChannelCount &&
            forceLowestBitrate == other.forceLowestBitrate &&
            forceHighestSupportedBitrate ==
                other.forceHighestSupportedBitrate &&
            listEquals(preferredVideoMimeTypes, other.preferredVideoMimeTypes) &&
            listEquals(preferredAudioMimeTypes, other.preferredAudioMimeTypes) &&
            exceedVideoConstraintsIfNecessary ==
                other.exceedVideoConstraintsIfNecessary;
  }

  @override
  int get hashCode => Object.hash(
    maxWidth,
    maxHeight,
    minWidth,
    minHeight,
    maxFrameRate,
    minFrameRate,
    maxVideoBitrate,
    minVideoBitrate,
    maxAudioBitrate,
    maxAudioChannelCount,
    forceLowestBitrate,
    forceHighestSupportedBitrate,
    Object.hashAll(preferredVideoMimeTypes),
    Object.hashAll(preferredAudioMimeTypes),
    exceedVideoConstraintsIfNecessary,
  );
}

/// Reports actual runtime support on the current device, OS version, view type,
/// and active media format for Media3 playback engine controls.
@immutable
class VideoPlaybackCapabilities {
  /// Constructs a [VideoPlaybackCapabilities].
  const VideoPlaybackCapabilities({
    required this.supportsDecoderConfiguration,
    required this.supportsAudioOffload,
    required this.isCurrentAudioTrackOffloadSupported,
    required this.isAudioOffloadGaplessSupported,
    required this.isAudioOffloadSpeedChangeSupported,
    required this.supportsWakeMode,
    required this.supportsVideoTrackDisabling,
    required this.supportsScrubbingMode,
    required this.supportsVideoChangeFrameRateStrategy,
    required this.supportsHandleAudioBecomingNoisy,
    required this.supportsBufferingConfiguration,
    required this.supportsNetworkRetryConfiguration,
    required this.supportsQualityConstraints,
  });

  /// Returns an instance where all advanced engine controls are unsupported.
  const VideoPlaybackCapabilities.unsupported()
    : supportsDecoderConfiguration = false,
      supportsAudioOffload = false,
      isCurrentAudioTrackOffloadSupported = false,
      isAudioOffloadGaplessSupported = false,
      isAudioOffloadSpeedChangeSupported = false,
      supportsWakeMode = false,
      supportsVideoTrackDisabling = false,
      supportsScrubbingMode = false,
      supportsVideoChangeFrameRateStrategy = false,
      supportsHandleAudioBecomingNoisy = false,
      supportsBufferingConfiguration = false,
      supportsNetworkRetryConfiguration = false,
      supportsQualityConstraints = false;

  /// Whether creation-time hardware/software decoder selection is supported.
  final bool supportsDecoderConfiguration;

  /// Whether platform audio offload preferences are supported (Android API 29+).
  final bool supportsAudioOffload;

  /// Whether the active audio format currently supports offloaded playback.
  final bool isCurrentAudioTrackOffloadSupported;

  /// Whether offloaded playback supports gapless transitions for the current track.
  final bool isAudioOffloadGaplessSupported;

  /// Whether offloaded playback supports speed changes for the current track.
  final bool isAudioOffloadSpeedChangeSupported;

  /// Whether [VideoWakeMode] can actually acquire Android wake locks (requires
  /// `android.permission.WAKE_LOCK`).
  final bool supportsWakeMode;

  /// Whether disabling/enabling the video track at runtime is supported.
  final bool supportsVideoTrackDisabling;

  /// Whether Media3 scrubbing mode and parameters are supported.
  final bool supportsScrubbingMode;

  /// Whether display frame-rate switching actually takes effect on this player
  /// (`PlatformView` on Android API 30+).
  final bool supportsVideoChangeFrameRateStrategy;

  /// Whether pausing automatically on audio becoming noisy is supported.
  final bool supportsHandleAudioBecomingNoisy;

  /// Whether custom streaming/local RAM buffering configuration is supported.
  final bool supportsBufferingConfiguration;

  /// Whether custom network timeouts, RTSP TCP forcing, and load retry policies
  /// are supported.
  final bool supportsNetworkRetryConfiguration;

  /// Whether dynamic adaptive quality and bitrate constraints are supported.
  final bool supportsQualityConstraints;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoPlaybackCapabilities &&
            runtimeType == other.runtimeType &&
            supportsDecoderConfiguration ==
                other.supportsDecoderConfiguration &&
            supportsAudioOffload == other.supportsAudioOffload &&
            isCurrentAudioTrackOffloadSupported ==
                other.isCurrentAudioTrackOffloadSupported &&
            isAudioOffloadGaplessSupported ==
                other.isAudioOffloadGaplessSupported &&
            isAudioOffloadSpeedChangeSupported ==
                other.isAudioOffloadSpeedChangeSupported &&
            supportsWakeMode == other.supportsWakeMode &&
            supportsVideoTrackDisabling == other.supportsVideoTrackDisabling &&
            supportsScrubbingMode == other.supportsScrubbingMode &&
            supportsVideoChangeFrameRateStrategy ==
                other.supportsVideoChangeFrameRateStrategy &&
            supportsHandleAudioBecomingNoisy ==
                other.supportsHandleAudioBecomingNoisy &&
            supportsBufferingConfiguration ==
                other.supportsBufferingConfiguration &&
            supportsNetworkRetryConfiguration ==
                other.supportsNetworkRetryConfiguration &&
            supportsQualityConstraints == other.supportsQualityConstraints;
  }

  @override
  int get hashCode => Object.hash(
    supportsDecoderConfiguration,
    supportsAudioOffload,
    isCurrentAudioTrackOffloadSupported,
    isAudioOffloadGaplessSupported,
    isAudioOffloadSpeedChangeSupported,
    supportsWakeMode,
    supportsVideoTrackDisabling,
    supportsScrubbingMode,
    supportsVideoChangeFrameRateStrategy,
    supportsHandleAudioBecomingNoisy,
    supportsBufferingConfiguration,
    supportsNetworkRetryConfiguration,
    supportsQualityConstraints,
  );
}
