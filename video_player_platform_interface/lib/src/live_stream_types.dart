// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Classification of the currently loaded media stream.
enum VideoStreamType {
  /// The timeline window has not been resolved or the platform does not report
  /// stream window metadata.
  unknown,

  /// Standard on-demand or finite recorded media.
  standard,

  /// Live stream without a seekable DVR time-shift window.
  live,

  /// Live stream supporting seeking within a sliding or growing DVR window.
  liveDvr,
}

/// Describes the active native timeline window, live streaming state, and
/// dynamic DVR bounds for the current media item.
@immutable
class VideoPlaybackWindow {
  /// Constructs a [VideoPlaybackWindow].
  const VideoPlaybackWindow({
    required this.isKnown,
    required this.streamType,
    required this.isLive,
    required this.isDynamic,
    required this.isSeekable,
    required this.isDvrSupported,
    required this.canSeekToLive,
    this.startOffset = Duration.zero,
    this.duration,
    this.defaultPosition,
    this.windowStartTime,
    this.periodRevision,
    this.positionInFirstPeriodMs,
    this.nativeLiveOffset,
    this.capturedPosition,
    this.observedAt,
  });

  /// Returns an instance representing an unresolved or unavailable window.
  const VideoPlaybackWindow.unknown()
    : isKnown = false,
      streamType = VideoStreamType.unknown,
      isLive = false,
      isDynamic = false,
      isSeekable = false,
      isDvrSupported = false,
      canSeekToLive = false,
      startOffset = Duration.zero,
      duration = null,
      defaultPosition = null,
      windowStartTime = null,
      periodRevision = null,
      positionInFirstPeriodMs = null,
      nativeLiveOffset = null,
      capturedPosition = null,
      observedAt = null;

  /// Whether the native player has a non-placeholder timeline window.
  final bool isKnown;

  /// Classification distinguishing normal content, live-only streams, and
  /// live streams with DVR support.
  final VideoStreamType streamType;

  /// Whether the current media item represents a live broadcast.
  final bool isLive;

  /// Whether the timeline window is dynamic and may update over time.
  final bool isDynamic;

  /// Whether seeking within the current window is actually permitted.
  final bool isSeekable;

  /// Whether this is a live stream with a seekable DVR window.
  final bool isDvrSupported;

  /// Whether jumping to the live edge via `seekToLivePosition` is available.
  final bool canSeekToLive;

  /// Start offset of the seekable window relative to the window origin.
  final Duration startOffset;

  /// Current duration of the timeline or DVR window, or `null` if unknown.
  final Duration? duration;

  /// Default target position within the window (typically the live edge for
  /// live/DVR streams), or `null` if unset.
  final Duration? defaultPosition;

  /// UTC wall-clock start time of the window when provided by the manifest.
  final DateTime? windowStartTime;

  /// Monotonic native period generation identifier used to validate sliding
  /// window seek translation.
  final int? periodRevision;

  /// Window start offset inside its first period in milliseconds, used as a
  /// fallback anchor for sliding DVR seek translation when [windowStartTime]
  /// is unavailable.
  final int? positionInFirstPeriodMs;

  /// Native live offset reported by the player (`ExoPlayer.currentLiveOffset`)
  /// when this snapshot was captured.
  final Duration? nativeLiveOffset;

  /// Playback position captured alongside [nativeLiveOffset] so wall-clock
  /// advancement between manifest updates keeps live offset accurate.
  final Duration? capturedPosition;

  /// Local UTC timestamp when this live window snapshot was observed.
  final DateTime? observedAt;

  /// End offset of the window relative to [startOffset].
  Duration get endOffset => duration ?? Duration.zero;

  /// UTC wall-clock end time of the window, when both [windowStartTime] and
  /// [duration] are available.
  DateTime? get windowEndTime {
    final DateTime? start = windowStartTime;
    final Duration? windowDuration = duration;
    if (start == null || windowDuration == null) {
      return null;
    }
    return start.add(windowDuration);
  }

  /// Computes how far [currentPosition] is behind the live edge target, or
  /// `null` when not live or when live edge bounds are unknown.
  Duration? liveOffsetFor(Duration currentPosition, {DateTime? now}) {
    if (!isLive) {
      return null;
    }
    if (nativeLiveOffset != null && capturedPosition != null) {
      final Duration elapsed = (isDynamic && observedAt != null)
          ? (now ?? DateTime.now().toUtc()).difference(observedAt!)
          : Duration.zero;
      final Duration safeElapsed =
          elapsed.isNegative ? Duration.zero : elapsed;
      final Duration liveEdge =
          capturedPosition! + nativeLiveOffset! + safeElapsed;
      final Duration delta = liveEdge - currentPosition;
      return delta.isNegative ? Duration.zero : delta;
    }
    final Duration? liveTarget = defaultPosition ?? duration;
    if (liveTarget == null) {
      return null;
    }
    final Duration delta = liveTarget - currentPosition;
    return delta.isNegative ? Duration.zero : delta;
  }

  /// Whether [currentPosition] is within [tolerance] of the live edge.
  bool isAtLiveEdge(
    Duration currentPosition, {
    Duration tolerance = const Duration(seconds: 15),
  }) {
    if (!isLive) {
      return false;
    }
    final Duration? offset = liveOffsetFor(currentPosition);
    if (offset == null) {
      return !isDvrSupported;
    }
    return offset <= tolerance;
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoPlaybackWindow &&
            runtimeType == other.runtimeType &&
            isKnown == other.isKnown &&
            streamType == other.streamType &&
            isLive == other.isLive &&
            isDynamic == other.isDynamic &&
            isSeekable == other.isSeekable &&
            isDvrSupported == other.isDvrSupported &&
            canSeekToLive == other.canSeekToLive &&
            startOffset == other.startOffset &&
            duration == other.duration &&
            defaultPosition == other.defaultPosition &&
            windowStartTime == other.windowStartTime &&
            periodRevision == other.periodRevision &&
            positionInFirstPeriodMs == other.positionInFirstPeriodMs &&
            nativeLiveOffset == other.nativeLiveOffset &&
            capturedPosition == other.capturedPosition;
  }

  @override
  int get hashCode => Object.hash(
    isKnown,
    streamType,
    isLive,
    isDynamic,
    isSeekable,
    isDvrSupported,
    canSeekToLive,
    startOffset,
    duration,
    defaultPosition,
    windowStartTime,
    periodRevision,
    positionInFirstPeriodMs,
    nativeLiveOffset,
    capturedPosition,
  );

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoPlaybackWindow')}('
      'isKnown: $isKnown, '
      'streamType: $streamType, '
      'isLive: $isLive, '
      'isDynamic: $isDynamic, '
      'isSeekable: $isSeekable, '
      'isDvrSupported: $isDvrSupported, '
      'canSeekToLive: $canSeekToLive, '
      'startOffset: $startOffset, '
      'duration: $duration, '
      'defaultPosition: $defaultPosition, '
      'windowStartTime: $windowStartTime)';
}
