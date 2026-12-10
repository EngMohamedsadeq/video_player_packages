// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:video_player_extended_platform_interface/video_player_platform_interface.dart';

import 'messages.g.dart';

/// Converts Pigeon [PlatformPlaybackWindow] to [VideoPlaybackWindow].
VideoPlaybackWindow playbackWindowFromPigeon(PlatformPlaybackWindow window) {
  return VideoPlaybackWindow(
    isKnown: window.isKnown,
    streamType: switch (window.streamType) {
      PlatformStreamType.unknown => VideoStreamType.unknown,
      PlatformStreamType.standard => VideoStreamType.standard,
      PlatformStreamType.live => VideoStreamType.live,
      PlatformStreamType.liveDvr => VideoStreamType.liveDvr,
    },
    isLive: window.isLive,
    isDynamic: window.isDynamic,
    isSeekable: window.isSeekable,
    isDvrSupported: window.isDvrSupported,
    canSeekToLive: window.canSeekToLive,
    duration: window.durationMs == null ? null : Duration(milliseconds: window.durationMs!),
    defaultPosition: window.defaultPositionMs == null
        ? null
        : Duration(milliseconds: window.defaultPositionMs!),
    windowStartTime: window.windowStartTimeMs == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(window.windowStartTimeMs!, isUtc: true),
    periodRevision: window.periodRevision,
    positionInFirstPeriodMs: window.positionInFirstPeriodMs,
    nativeLiveOffset: window.nativeLiveOffsetMs == null
        ? null
        : Duration(milliseconds: window.nativeLiveOffsetMs!),
    capturedPosition: window.capturedPositionMs == null
        ? null
        : Duration(milliseconds: window.capturedPositionMs!),
    observedAt: window.isLive ? DateTime.now().toUtc() : null,
  );
}

/// Converts a list of Pigeon [ExoPlayerSubtitleTrackData] objects to
/// [VideoSubtitleTrack] instances.
List<VideoSubtitleTrack> subtitleTracksFromPigeon(List<ExoPlayerSubtitleTrackData> tracks) {
  return List<VideoSubtitleTrack>.unmodifiable(
    tracks.map(
      (ExoPlayerSubtitleTrackData track) => VideoSubtitleTrack(
        id: '${track.groupIndex}_${track.trackIndex}',
        isSelected: track.isSelected,
        label: track.label,
        language: track.language,
        mimeType: track.mimeType,
        codecs: track.codecs,
        isDefault: track.isDefault,
        isForced: track.isForced,
        isAutoSelect: track.isAutoSelect,
        isClosedCaption: track.isClosedCaption,
        accessibilityChannel: track.accessibilityChannel,
      ),
    ),
  );
}

/// Converts a list of Pigeon [PlatformSubtitleCue] objects to
/// [VideoSubtitleCue] instances.
List<VideoSubtitleCue> subtitleCuesFromPigeon(List<PlatformSubtitleCue> cues) {
  return List<VideoSubtitleCue>.unmodifiable(
    cues.map(
      (PlatformSubtitleCue cue) => VideoSubtitleCue(
        text: cue.text,
        spans: List<VideoSubtitleSpan>.unmodifiable(cue.spans.map(_subtitleSpanFromPigeon)),
        bitmapPngBytes: cue.bitmapPngBytes,
        bitmapWidth: cue.bitmapWidth,
        bitmapHeightPx: cue.bitmapHeightPx,
        textAlignment: _alignmentFromPigeon(cue.textAlignment),
        multiRowAlignment: _alignmentFromPigeon(cue.multiRowAlignment),
        line: cue.line,
        lineType: _lineTypeFromPigeon(cue.lineType),
        lineAnchor: _anchorTypeFromPigeon(cue.lineAnchor),
        position: cue.position,
        positionAnchor: _anchorTypeFromPigeon(cue.positionAnchor),
        size: cue.size,
        bitmapHeight: cue.bitmapHeight,
        windowColor: cue.windowColor,
        textSizeType: _textSizeTypeFromPigeon(cue.textSizeType),
        textSize: cue.textSize,
        verticalType: _verticalTypeFromPigeon(cue.verticalType),
        shearDegrees: cue.shearDegrees,
        zIndex: cue.zIndex,
      ),
    ),
  );
}

/// Converts Pigeon [PlatformEqualizerState] to [VideoEqualizerState].
VideoEqualizerState equalizerStateFromPigeon(PlatformEqualizerState state) {
  return VideoEqualizerState(
    isSupported: state.isSupported,
    hasControl: state.hasControl,
    isEnabled: state.isEnabled,
    audioSessionId: state.audioSessionId,
    minLevelMillibels: state.minLevelMillibels,
    maxLevelMillibels: state.maxLevelMillibels,
    bands: List<VideoEqualizerBand>.unmodifiable(
      state.bands.map(
        (PlatformEqualizerBand band) => VideoEqualizerBand(
          index: band.index,
          centerFrequencyMillihertz: band.centerFrequencyMillihertz,
          minFrequencyMillihertz: band.minFrequencyMillihertz,
          maxFrequencyMillihertz: band.maxFrequencyMillihertz,
          levelMillibels: band.levelMillibels,
        ),
      ),
    ),
    presets: List<VideoEqualizerPreset>.unmodifiable(
      state.presets.map(
        (PlatformEqualizerPreset preset) =>
            VideoEqualizerPreset(index: preset.index, name: preset.name),
      ),
    ),
    currentPresetIndex: state.currentPresetIndex,
    isBlockedByAudioOffload: state.isBlockedByAudioOffload,
  );
}

VideoSubtitleSpan _subtitleSpanFromPigeon(PlatformSubtitleSpan span) {
  return VideoSubtitleSpan(
    start: span.start,
    end: span.end,
    isBold: span.isBold,
    isItalic: span.isItalic,
    isUnderline: span.isUnderline,
    isStrikethrough: span.isStrikethrough,
    foregroundColor: span.foregroundColor,
    backgroundColor: span.backgroundColor,
    relativeFontSize: span.relativeFontSize,
    absoluteFontSize: span.absoluteFontSize,
    isFontSizeDip: span.isFontSizeDip,
    fontFamily: span.fontFamily,
    isSuperscript: span.isSuperscript,
    isSubscript: span.isSubscript,
    rubyText: span.rubyText,
    rubyPosition: _annotationPositionFromPigeon(span.rubyPosition),
    emphasisShape: _emphasisShapeFromPigeon(span.emphasisShape),
    emphasisFill: _emphasisFillFromPigeon(span.emphasisFill),
    emphasisPosition: _annotationPositionFromPigeon(span.emphasisPosition),
    isHorizontalInVerticalContext: span.isHorizontalInVerticalContext,
    voiceName: span.voiceName,
  );
}

VideoSubtitleAlignment? _alignmentFromPigeon(PlatformSubtitleAlignment? alignment) {
  return switch (alignment) {
    PlatformSubtitleAlignment.normal => VideoSubtitleAlignment.normal,
    PlatformSubtitleAlignment.opposite => VideoSubtitleAlignment.opposite,
    PlatformSubtitleAlignment.center => VideoSubtitleAlignment.center,
    null => null,
  };
}

VideoSubtitleLineType? _lineTypeFromPigeon(PlatformSubtitleLineType? lineType) {
  return switch (lineType) {
    PlatformSubtitleLineType.fraction => VideoSubtitleLineType.fraction,
    PlatformSubtitleLineType.number => VideoSubtitleLineType.number,
    null => null,
  };
}

VideoSubtitleAnchorType? _anchorTypeFromPigeon(PlatformSubtitleAnchorType? anchorType) {
  return switch (anchorType) {
    PlatformSubtitleAnchorType.start => VideoSubtitleAnchorType.start,
    PlatformSubtitleAnchorType.middle => VideoSubtitleAnchorType.middle,
    PlatformSubtitleAnchorType.end => VideoSubtitleAnchorType.end,
    null => null,
  };
}

VideoSubtitleTextSizeType? _textSizeTypeFromPigeon(PlatformSubtitleTextSizeType? sizeType) {
  return switch (sizeType) {
    PlatformSubtitleTextSizeType.fractional => VideoSubtitleTextSizeType.fractional,
    PlatformSubtitleTextSizeType.fractionalIgnorePadding =>
      VideoSubtitleTextSizeType.fractionalIgnorePadding,
    PlatformSubtitleTextSizeType.absolute => VideoSubtitleTextSizeType.absolute,
    null => null,
  };
}

VideoSubtitleVerticalType? _verticalTypeFromPigeon(PlatformSubtitleVerticalType? verticalType) {
  return switch (verticalType) {
    PlatformSubtitleVerticalType.rightToLeft => VideoSubtitleVerticalType.rightToLeft,
    PlatformSubtitleVerticalType.leftToRight => VideoSubtitleVerticalType.leftToRight,
    null => null,
  };
}

VideoSubtitleAnnotationPosition? _annotationPositionFromPigeon(
  PlatformSubtitleAnnotationPosition? position,
) {
  return switch (position) {
    PlatformSubtitleAnnotationPosition.unknown => VideoSubtitleAnnotationPosition.unknown,
    PlatformSubtitleAnnotationPosition.before => VideoSubtitleAnnotationPosition.before,
    PlatformSubtitleAnnotationPosition.after => VideoSubtitleAnnotationPosition.after,
    null => null,
  };
}

VideoSubtitleEmphasisShape? _emphasisShapeFromPigeon(PlatformSubtitleEmphasisShape? shape) {
  return switch (shape) {
    PlatformSubtitleEmphasisShape.none => VideoSubtitleEmphasisShape.none,
    PlatformSubtitleEmphasisShape.circle => VideoSubtitleEmphasisShape.circle,
    PlatformSubtitleEmphasisShape.dot => VideoSubtitleEmphasisShape.dot,
    PlatformSubtitleEmphasisShape.sesame => VideoSubtitleEmphasisShape.sesame,
    null => null,
  };
}

VideoSubtitleEmphasisFill? _emphasisFillFromPigeon(PlatformSubtitleEmphasisFill? fill) {
  return switch (fill) {
    PlatformSubtitleEmphasisFill.unknown => VideoSubtitleEmphasisFill.unknown,
    PlatformSubtitleEmphasisFill.filled => VideoSubtitleEmphasisFill.filled,
    PlatformSubtitleEmphasisFill.open => VideoSubtitleEmphasisFill.open,
    null => null,
  };
}

/// Converts Pigeon [PlatformPlaybackCapabilities] to [VideoPlaybackCapabilities].
VideoPlaybackCapabilities playbackCapabilitiesFromPigeon(PlatformPlaybackCapabilities caps) {
  return VideoPlaybackCapabilities(
    supportsDecoderConfiguration: caps.supportsDecoderConfiguration,
    supportsAudioOffload: caps.supportsAudioOffload,
    isCurrentAudioTrackOffloadSupported: caps.isCurrentAudioTrackOffloadSupported,
    isAudioOffloadGaplessSupported: caps.isAudioOffloadGaplessSupported,
    isAudioOffloadSpeedChangeSupported: caps.isAudioOffloadSpeedChangeSupported,
    supportsWakeMode: caps.supportsWakeMode,
    supportsVideoTrackDisabling: caps.supportsVideoTrackDisabling,
    supportsScrubbingMode: caps.supportsScrubbingMode,
    supportsVideoChangeFrameRateStrategy: caps.supportsVideoChangeFrameRateStrategy,
    supportsHandleAudioBecomingNoisy: caps.supportsHandleAudioBecomingNoisy,
    supportsBufferingConfiguration: caps.supportsBufferingConfiguration,
    supportsNetworkRetryConfiguration: caps.supportsNetworkRetryConfiguration,
    supportsQualityConstraints: caps.supportsQualityConstraints,
  );
}

/// Converts [VideoDecoderOptions] to Pigeon [PlatformDecoderOptions].
PlatformDecoderOptions decoderOptionsToPigeon(VideoDecoderOptions options) {
  return PlatformDecoderOptions(
    decoderMode: switch (options.decoderMode) {
      VideoDecoderMode.auto => PlatformDecoderMode.auto,
      VideoDecoderMode.preferHardware => PlatformDecoderMode.preferHardware,
      VideoDecoderMode.preferSoftware => PlatformDecoderMode.preferSoftware,
      VideoDecoderMode.hardwareOnly => PlatformDecoderMode.hardwareOnly,
      VideoDecoderMode.softwareOnly => PlatformDecoderMode.softwareOnly,
    },
    enableDecoderFallback: options.enableDecoderFallback,
  );
}

/// Converts [VideoBufferOptions] to Pigeon [PlatformBufferOptions].
PlatformBufferOptions bufferOptionsToPigeon(VideoBufferOptions options) {
  PlatformBufferDurations? mapDurations(VideoBufferDurations? durations) {
    if (durations == null) {
      return null;
    }
    return PlatformBufferDurations(
      minBufferMs: durations.minBufferMs,
      maxBufferMs: durations.maxBufferMs,
      bufferForPlaybackMs: durations.bufferForPlaybackMs,
      bufferForPlaybackAfterRebufferMs: durations.bufferForPlaybackAfterRebufferMs,
    );
  }

  return PlatformBufferOptions(
    streamingBuffer: mapDurations(options.streamingBuffer),
    localBuffer: mapDurations(options.localBuffer),
    targetBufferBytes: options.targetBufferBytes,
    prioritizeTimeOverSizeThresholdsForStreaming:
        options.prioritizeTimeOverSizeThresholdsForStreaming,
    prioritizeTimeOverSizeThresholdsForLocalPlayback:
        options.prioritizeTimeOverSizeThresholdsForLocalPlayback,
    backBufferDurationMs: options.backBufferDurationMs,
    retainBackBufferFromKeyframe: options.retainBackBufferFromKeyframe,
  );
}

/// Converts [VideoNetworkOptions] to Pigeon [PlatformNetworkOptions].
PlatformNetworkOptions networkOptionsToPigeon(VideoNetworkOptions options) {
  return PlatformNetworkOptions(
    connectTimeoutMs: options.connectTimeout?.inMilliseconds,
    readTimeoutMs: options.readTimeout?.inMilliseconds,
    rtspTimeoutMs: options.rtspTimeout?.inMilliseconds,
    forceRtspTcp: options.forceRtspTcp,
    minimumLoadableRetryCount: options.minimumLoadableRetryCount,
    initialRetryDelayMs: options.initialRetryDelay?.inMilliseconds,
    maxRetryDelayMs: options.maxRetryDelay?.inMilliseconds,
    initialBitrateEstimate: options.initialBitrateEstimate,
  );
}

/// Converts [VideoAudioOffloadPreferences] to Pigeon [PlatformAudioOffloadPreferences].
PlatformAudioOffloadPreferences audioOffloadPreferencesToPigeon(
  VideoAudioOffloadPreferences prefs,
) {
  return PlatformAudioOffloadPreferences(
    mode: switch (prefs.mode) {
      VideoAudioOffloadMode.disabled => PlatformAudioOffloadMode.disabled,
      VideoAudioOffloadMode.enabled => PlatformAudioOffloadMode.enabled,
      VideoAudioOffloadMode.required => PlatformAudioOffloadMode.required,
    },
    isGaplessSupportRequired: prefs.isGaplessSupportRequired,
    isSpeedChangeSupportRequired: prefs.isSpeedChangeSupportRequired,
  );
}

/// Converts [VideoWakeMode] to Pigeon [PlatformWakeMode].
PlatformWakeMode wakeModeToPigeon(VideoWakeMode mode) {
  return switch (mode) {
    VideoWakeMode.none => PlatformWakeMode.none,
    VideoWakeMode.local => PlatformWakeMode.local,
    VideoWakeMode.network => PlatformWakeMode.network,
  };
}

/// Converts [VideoFrameRateStrategy] to Pigeon [PlatformVideoFrameRateStrategy].
PlatformVideoFrameRateStrategy videoFrameRateStrategyToPigeon(VideoFrameRateStrategy strategy) {
  return switch (strategy) {
    VideoFrameRateStrategy.off => PlatformVideoFrameRateStrategy.off,
    VideoFrameRateStrategy.onlyIfSeamless => PlatformVideoFrameRateStrategy.onlyIfSeamless,
  };
}

/// Converts [VideoScrubbingParameters] to Pigeon [PlatformScrubbingModeParameters].
PlatformScrubbingModeParameters scrubbingParametersToPigeon(VideoScrubbingParameters params) {
  return PlatformScrubbingModeParameters(
    disableAudioTrack: params.disableAudioTrack,
    disableMetadataTrack: params.disableMetadataTrack,
    fractionalSeekToleranceBefore: params.fractionalSeekToleranceBefore,
    fractionalSeekToleranceAfter: params.fractionalSeekToleranceAfter,
    shouldIncreaseCodecOperatingRate: params.shouldIncreaseCodecOperatingRate,
    allowSkippingMediaCodecFlush: params.allowSkippingMediaCodecFlush,
    allowSkippingKeyFrameReset: params.allowSkippingKeyFrameReset,
    shouldEnableDynamicScheduling: params.shouldEnableDynamicScheduling,
    useDecodeOnlyFlag: params.useDecodeOnlyFlag,
  );
}

/// Converts [VideoQualityConstraints] to Pigeon [PlatformQualityConstraints].
PlatformQualityConstraints qualityConstraintsToPigeon(VideoQualityConstraints constraints) {
  return PlatformQualityConstraints(
    maxWidth: constraints.maxWidth,
    maxHeight: constraints.maxHeight,
    minWidth: constraints.minWidth,
    minHeight: constraints.minHeight,
    maxFrameRate: constraints.maxFrameRate,
    minFrameRate: constraints.minFrameRate,
    maxVideoBitrate: constraints.maxVideoBitrate,
    minVideoBitrate: constraints.minVideoBitrate,
    maxAudioBitrate: constraints.maxAudioBitrate,
    maxAudioChannelCount: constraints.maxAudioChannelCount,
    forceLowestBitrate: constraints.forceLowestBitrate,
    forceHighestSupportedBitrate: constraints.forceHighestSupportedBitrate,
    preferredVideoMimeTypes: constraints.preferredVideoMimeTypes,
    preferredAudioMimeTypes: constraints.preferredAudioMimeTypes,
    exceedVideoConstraintsIfNecessary: constraints.exceedVideoConstraintsIfNecessary,
  );
}
