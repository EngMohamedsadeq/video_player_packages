// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/io/flutter/plugins/videoplayer/Messages.kt',
    kotlinOptions: KotlinOptions(package: 'io.flutter.plugins.videoplayer'),
    copyrightHeader: 'pigeons/copyright.txt',
  ),
)
/// Pigeon equivalent of video_platform_interface's VideoFormat.
enum PlatformVideoFormat { dash, hls, ss }

/// Pigeon equivalent of Player's playback state.
/// https://developer.android.com/media/media3/exoplayer/listening-to-player-events#playback-state
enum PlatformPlaybackState { idle, buffering, ready, ended, unknown }

/// Classification of the current media stream.
enum PlatformStreamType { unknown, standard, live, liveDvr }

/// Text alignment inside a subtitle cue box.
enum PlatformSubtitleAlignment { normal, opposite, center }

/// Line positioning unit for a subtitle cue.
enum PlatformSubtitleLineType { fraction, number }

/// Anchor edge for subtitle cue positioning.
enum PlatformSubtitleAnchorType { start, middle, end }

/// Font size unit for a subtitle cue.
enum PlatformSubtitleTextSizeType { fractional, fractionalIgnorePadding, absolute }

/// Vertical writing orientation for a subtitle cue.
enum PlatformSubtitleVerticalType { rightToLeft, leftToRight }

/// Placement of a ruby or emphasis annotation relative to base text.
enum PlatformSubtitleAnnotationPosition { unknown, before, after }

/// Shape of a subtitle emphasis mark.
enum PlatformSubtitleEmphasisShape { none, circle, dot, sesame }

/// Fill style of a subtitle emphasis mark.
enum PlatformSubtitleEmphasisFill { unknown, filled, open }

/// Decoder selection strategy applied when building ExoPlayer renderers.
enum PlatformDecoderMode { auto, preferHardware, preferSoftware, hardwareOnly, softwareOnly }

/// Audio offload policy passed through TrackSelectionParameters.
enum PlatformAudioOffloadMode { disabled, enabled, required }

/// CPU/Wi-Fi wake lock mode managed by ExoPlayer.
enum PlatformWakeMode { none, local, network }

/// Frame rate change strategy applied on supported surfaces.
enum PlatformVideoFrameRateStrategy { off, onlyIfSeamless }

sealed class PlatformVideoEvent {}

/// Sent when the video is initialized and ready to play.
class InitializationEvent extends PlatformVideoEvent {
  /// The video duration in milliseconds.
  late final int duration;

  /// The width of the video in pixels.
  late final int width;

  /// The height of the video in pixels.
  late final int height;

  /// The rotation that should be applied during playback.
  late final int rotationCorrection;
}

/// Sent when the video state changes.
///
/// Corresponds to ExoPlayer's onPlaybackStateChanged.
class PlaybackStateChangeEvent extends PlatformVideoEvent {
  late final PlatformPlaybackState state;
}

/// Sent when the video starts or stops playing.
///
/// Corresponds to ExoPlayer's onIsPlayingChanged.
class IsPlayingStateEvent extends PlatformVideoEvent {
  late final bool isPlaying;
}

/// Sent when audio tracks change.
///
/// This includes when the selected audio track changes after calling selectAudioTrack.
/// Corresponds to ExoPlayer's onTracksChanged.
class AudioTrackChangedEvent extends PlatformVideoEvent {
  /// The ID of the newly selected audio track, if any.
  late final String? selectedTrackId;
}

/// Sent when video tracks change.
///
/// This includes when the selected video track changes after calling selectVideoTrack.
/// Corresponds to ExoPlayer's onTracksChanged.
class VideoTrackChangedEvent extends PlatformVideoEvent {
  /// The ID of the newly selected video track, if any.
  /// Will be null when auto quality selection is enabled.
  late final String? selectedTrackId;
}

/// Sent when the native playback window, live status, or DVR bounds change.
class PlaybackWindowChangedEvent extends PlatformVideoEvent {
  late final PlatformPlaybackWindow window;
}

/// Sent when embedded subtitle tracks or their selection state change.
class SubtitleTracksChangedEvent extends PlatformVideoEvent {
  late final List<ExoPlayerSubtitleTrackData> tracks;
}

/// Sent when embedded subtitle track selection changes.
class SubtitleTrackChangedEvent extends PlatformVideoEvent {
  /// The ID of the newly selected subtitle track, if any.
  late final String? selectedTrackId;
}

/// Sent when synchronized embedded subtitle cues change.
class SubtitleCuesChangedEvent extends PlatformVideoEvent {
  late final List<PlatformSubtitleCue> cues;
}

/// Sent when the native audio equalizer availability, control, or settings change.
class EqualizerStateChangedEvent extends PlatformVideoEvent {
  late final PlatformEqualizerState state;
}

/// Sent when runtime playback engine capabilities change.
class PlaybackCapabilitiesChangedEvent extends PlatformVideoEvent {
  late final PlatformPlaybackCapabilities capabilities;
}

/// Sent when whether video track decoding is enabled changes.
class VideoTrackEnabledChangedEvent extends PlatformVideoEvent {
  late final bool isEnabled;
}

/// Information passed to the platform view creation.
class PlatformVideoViewCreationParams {
  const PlatformVideoViewCreationParams({required this.playerId});

  final int playerId;
}

class CreationOptions {
  CreationOptions({
    required this.uri,
    required this.httpHeaders,
    this.formatHint,
    this.userAgent,
    this.backBufferDurationMs,
    this.decoderOptions,
    this.bufferOptions,
    this.networkOptions,
    this.audioOffloadPreferences,
    this.wakeMode,
    this.handleAudioBecomingNoisy,
    this.scrubbingParameters,
    this.videoFrameRateStrategy,
    this.qualityConstraints,
  });
  String uri;
  PlatformVideoFormat? formatHint;
  Map<String, String> httpHeaders;
  String? userAgent;
  int? backBufferDurationMs;
  PlatformDecoderOptions? decoderOptions;
  PlatformBufferOptions? bufferOptions;
  PlatformNetworkOptions? networkOptions;
  PlatformAudioOffloadPreferences? audioOffloadPreferences;
  PlatformWakeMode? wakeMode;
  bool? handleAudioBecomingNoisy;
  PlatformScrubbingModeParameters? scrubbingParameters;
  PlatformVideoFrameRateStrategy? videoFrameRateStrategy;
  PlatformQualityConstraints? qualityConstraints;
}

class TexturePlayerIds {
  TexturePlayerIds({required this.playerId, required this.textureId});

  final int playerId;
  final int textureId;
}

class PlaybackState {
  PlaybackState({required this.playPosition, required this.bufferPosition});

  /// The current playback position, in milliseconds.
  final int playPosition;

  /// The current buffer position, in milliseconds.
  final int bufferPosition;
}

/// Represents an audio track in a video.
class AudioTrackMessage {
  AudioTrackMessage({
    required this.id,
    required this.label,
    required this.language,
    required this.isSelected,
    this.bitrate,
    this.sampleRate,
    this.channelCount,
    this.codec,
  });

  String id;
  String label;
  String language;
  bool isSelected;
  int? bitrate;
  int? sampleRate;
  int? channelCount;
  String? codec;
}

/// Raw audio track data from ExoPlayer Format objects.
class ExoPlayerAudioTrackData {
  ExoPlayerAudioTrackData({
    required this.groupIndex,
    required this.trackIndex,
    this.label,
    this.language,
    required this.isSelected,
    this.bitrate,
    this.sampleRate,
    this.channelCount,
    this.codec,
  });

  int groupIndex;
  int trackIndex;
  String? label;
  String? language;
  bool isSelected;
  int? bitrate;
  int? sampleRate;
  int? channelCount;
  String? codec;
}

/// Container for raw audio track data from Android ExoPlayer.
class NativeAudioTrackData {
  NativeAudioTrackData({this.exoPlayerTracks});

  /// ExoPlayer-based tracks
  List<ExoPlayerAudioTrackData>? exoPlayerTracks;
}

/// Raw video track data from ExoPlayer Format objects.
class ExoPlayerVideoTrackData {
  ExoPlayerVideoTrackData({
    required this.groupIndex,
    required this.trackIndex,
    this.label,
    required this.isSelected,
    this.bitrate,
    this.width,
    this.height,
    this.frameRate,
    this.codec,
  });

  int groupIndex;
  int trackIndex;
  String? label;
  bool isSelected;
  int? bitrate;
  int? width;
  int? height;
  double? frameRate;
  String? codec;
}

/// Container for raw video track data from Android ExoPlayer.
class NativeVideoTrackData {
  NativeVideoTrackData({this.exoPlayerTracks});

  /// ExoPlayer-based tracks
  List<ExoPlayerVideoTrackData>? exoPlayerTracks;
}

/// Raw subtitle track metadata from ExoPlayer Format objects.
class ExoPlayerSubtitleTrackData {
  ExoPlayerSubtitleTrackData({
    required this.groupIndex,
    required this.trackIndex,
    this.label,
    this.language,
    required this.isSelected,
    this.mimeType,
    this.codecs,
    required this.isDefault,
    required this.isForced,
    required this.isAutoSelect,
    required this.isClosedCaption,
    this.accessibilityChannel,
  });

  int groupIndex;
  int trackIndex;
  String? label;
  String? language;
  bool isSelected;
  String? mimeType;
  String? codecs;
  bool isDefault;
  bool isForced;
  bool isAutoSelect;
  bool isClosedCaption;
  int? accessibilityChannel;
}

/// Container for raw subtitle track data from Android ExoPlayer.
class NativeSubtitleTrackData {
  NativeSubtitleTrackData({this.exoPlayerTracks});

  List<ExoPlayerSubtitleTrackData>? exoPlayerTracks;
}

/// Inline text formatting span within a subtitle cue.
class PlatformSubtitleSpan {
  PlatformSubtitleSpan({
    required this.start,
    required this.end,
    required this.isBold,
    required this.isItalic,
    required this.isUnderline,
    required this.isStrikethrough,
    this.foregroundColor,
    this.backgroundColor,
    this.relativeFontSize,
    this.absoluteFontSize,
    required this.isFontSizeDip,
    this.fontFamily,
    required this.isSuperscript,
    required this.isSubscript,
    this.rubyText,
    this.rubyPosition,
    this.emphasisShape,
    this.emphasisFill,
    this.emphasisPosition,
    required this.isHorizontalInVerticalContext,
    this.voiceName,
  });

  int start;
  int end;
  bool isBold;
  bool isItalic;
  bool isUnderline;
  bool isStrikethrough;
  int? foregroundColor;
  int? backgroundColor;
  double? relativeFontSize;
  double? absoluteFontSize;
  bool isFontSizeDip;
  String? fontFamily;
  bool isSuperscript;
  bool isSubscript;
  String? rubyText;
  PlatformSubtitleAnnotationPosition? rubyPosition;
  PlatformSubtitleEmphasisShape? emphasisShape;
  PlatformSubtitleEmphasisFill? emphasisFill;
  PlatformSubtitleAnnotationPosition? emphasisPosition;
  bool isHorizontalInVerticalContext;
  String? voiceName;
}

/// Synchronized subtitle cue emitted by ExoPlayer.
class PlatformSubtitleCue {
  PlatformSubtitleCue({
    this.text,
    required this.spans,
    this.bitmapPngBytes,
    this.bitmapWidth,
    this.bitmapHeightPx,
    this.textAlignment,
    this.multiRowAlignment,
    this.line,
    this.lineType,
    this.lineAnchor,
    this.position,
    this.positionAnchor,
    this.size,
    this.bitmapHeight,
    this.windowColor,
    this.textSizeType,
    this.textSize,
    this.verticalType,
    required this.shearDegrees,
    required this.zIndex,
  });

  String? text;
  List<PlatformSubtitleSpan> spans;
  Uint8List? bitmapPngBytes;
  int? bitmapWidth;
  int? bitmapHeightPx;
  PlatformSubtitleAlignment? textAlignment;
  PlatformSubtitleAlignment? multiRowAlignment;
  double? line;
  PlatformSubtitleLineType? lineType;
  PlatformSubtitleAnchorType? lineAnchor;
  double? position;
  PlatformSubtitleAnchorType? positionAnchor;
  double? size;
  double? bitmapHeight;
  int? windowColor;
  PlatformSubtitleTextSizeType? textSizeType;
  double? textSize;
  PlatformSubtitleVerticalType? verticalType;
  double shearDegrees;
  int zIndex;
}

/// Equalizer frequency band description and current gain.
class PlatformEqualizerBand {
  PlatformEqualizerBand({
    required this.index,
    required this.centerFrequencyMillihertz,
    required this.minFrequencyMillihertz,
    required this.maxFrequencyMillihertz,
    required this.levelMillibels,
  });

  int index;
  int centerFrequencyMillihertz;
  int minFrequencyMillihertz;
  int maxFrequencyMillihertz;
  int levelMillibels;
}

/// Equalizer built-in preset descriptor.
class PlatformEqualizerPreset {
  PlatformEqualizerPreset({required this.index, required this.name});

  int index;
  String name;
}

/// Current state and capabilities of the Android Equalizer audio effect.
class PlatformEqualizerState {
  PlatformEqualizerState({
    required this.isSupported,
    required this.hasControl,
    required this.isEnabled,
    this.audioSessionId,
    required this.minLevelMillibels,
    required this.maxLevelMillibels,
    required this.bands,
    required this.presets,
    this.currentPresetIndex,
    required this.isBlockedByAudioOffload,
  });

  bool isSupported;
  bool hasControl;
  bool isEnabled;
  int? audioSessionId;
  int minLevelMillibels;
  int maxLevelMillibels;
  List<PlatformEqualizerBand> bands;
  List<PlatformEqualizerPreset> presets;
  int? currentPresetIndex;
  bool isBlockedByAudioOffload;
}

/// Snapshot of the current ExoPlayer Timeline.Window and live/DVR bounds.
class PlatformPlaybackWindow {
  PlatformPlaybackWindow({
    required this.isKnown,
    required this.streamType,
    required this.isLive,
    required this.isDynamic,
    required this.isSeekable,
    required this.isDvrSupported,
    required this.canSeekToLive,
    this.durationMs,
    this.defaultPositionMs,
    this.windowStartTimeMs,
    this.periodRevision,
    this.positionInFirstPeriodMs,
    this.nativeLiveOffsetMs,
    this.capturedPositionMs,
  });

  bool isKnown;
  PlatformStreamType streamType;
  bool isLive;
  bool isDynamic;
  bool isSeekable;
  bool isDvrSupported;
  bool canSeekToLive;
  int? durationMs;
  int? defaultPositionMs;
  int? windowStartTimeMs;
  int? periodRevision;
  int? positionInFirstPeriodMs;
  int? nativeLiveOffsetMs;
  int? capturedPositionMs;
}

/// Request parameters for seeking within a live or DVR window.
class PlaybackWindowSeekRequest {
  PlaybackWindowSeekRequest({
    required this.positionMs,
    this.originWindowStartTimeMs,
    this.originPeriodRevision,
    this.originPositionInFirstPeriodMs,
  });

  int positionMs;
  int? originWindowStartTimeMs;
  int? originPeriodRevision;
  int? originPositionInFirstPeriodMs;
}

/// Decoder selection configuration passed when creating a player.
class PlatformDecoderOptions {
  PlatformDecoderOptions({
    required this.decoderMode,
    required this.enableDecoderFallback,
  });

  PlatformDecoderMode decoderMode;
  bool enableDecoderFallback;
}

/// Buffer duration thresholds passed to Media3 DefaultLoadControl.
class PlatformBufferDurations {
  PlatformBufferDurations({
    required this.minBufferMs,
    required this.maxBufferMs,
    required this.bufferForPlaybackMs,
    required this.bufferForPlaybackAfterRebufferMs,
  });

  int minBufferMs;
  int maxBufferMs;
  int bufferForPlaybackMs;
  int bufferForPlaybackAfterRebufferMs;
}

/// Independent streaming vs local RAM buffering options for DefaultLoadControl.
class PlatformBufferOptions {
  PlatformBufferOptions({
    this.streamingBuffer,
    this.localBuffer,
    this.targetBufferBytes,
    this.prioritizeTimeOverSizeThresholdsForStreaming,
    this.prioritizeTimeOverSizeThresholdsForLocalPlayback,
    this.backBufferDurationMs,
    this.retainBackBufferFromKeyframe,
  });

  PlatformBufferDurations? streamingBuffer;
  PlatformBufferDurations? localBuffer;
  int? targetBufferBytes;
  bool? prioritizeTimeOverSizeThresholdsForStreaming;
  bool? prioritizeTimeOverSizeThresholdsForLocalPlayback;
  int? backBufferDurationMs;
  bool? retainBackBufferFromKeyframe;
}

/// Network timeouts, RTSP transport flags, retry policy, and bandwidth estimate.
class PlatformNetworkOptions {
  PlatformNetworkOptions({
    this.connectTimeoutMs,
    this.readTimeoutMs,
    this.rtspTimeoutMs,
    required this.forceRtspTcp,
    this.minimumLoadableRetryCount,
    this.initialRetryDelayMs,
    this.maxRetryDelayMs,
    this.initialBitrateEstimate,
  });

  int? connectTimeoutMs;
  int? readTimeoutMs;
  int? rtspTimeoutMs;
  bool forceRtspTcp;
  int? minimumLoadableRetryCount;
  int? initialRetryDelayMs;
  int? maxRetryDelayMs;
  int? initialBitrateEstimate;
}

/// Audio offload policy parameters for TrackSelectionParameters.
class PlatformAudioOffloadPreferences {
  PlatformAudioOffloadPreferences({
    required this.mode,
    required this.isGaplessSupportRequired,
    required this.isSpeedChangeSupportRequired,
  });

  PlatformAudioOffloadMode mode;
  bool isGaplessSupportRequired;
  bool isSpeedChangeSupportRequired;
}

/// Media3 ScrubbingModeParameters configuration.
class PlatformScrubbingModeParameters {
  PlatformScrubbingModeParameters({
    required this.disableAudioTrack,
    required this.disableMetadataTrack,
    this.fractionalSeekToleranceBefore,
    this.fractionalSeekToleranceAfter,
    required this.shouldIncreaseCodecOperatingRate,
    required this.allowSkippingMediaCodecFlush,
    required this.allowSkippingKeyFrameReset,
    required this.shouldEnableDynamicScheduling,
    required this.useDecodeOnlyFlag,
  });

  bool disableAudioTrack;
  bool disableMetadataTrack;
  double? fractionalSeekToleranceBefore;
  double? fractionalSeekToleranceAfter;
  bool shouldIncreaseCodecOperatingRate;
  bool allowSkippingMediaCodecFlush;
  bool allowSkippingKeyFrameReset;
  bool shouldEnableDynamicScheduling;
  bool useDecodeOnlyFlag;
}

/// Adaptive video/audio quality constraints applied via DefaultTrackSelector.
class PlatformQualityConstraints {
  PlatformQualityConstraints({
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
    required this.forceLowestBitrate,
    required this.forceHighestSupportedBitrate,
    required this.preferredVideoMimeTypes,
    required this.preferredAudioMimeTypes,
    required this.exceedVideoConstraintsIfNecessary,
  });

  int? maxWidth;
  int? maxHeight;
  int? minWidth;
  int? minHeight;
  int? maxFrameRate;
  int? minFrameRate;
  int? maxVideoBitrate;
  int? minVideoBitrate;
  int? maxAudioBitrate;
  int? maxAudioChannelCount;
  bool forceLowestBitrate;
  bool forceHighestSupportedBitrate;
  List<String> preferredVideoMimeTypes;
  List<String> preferredAudioMimeTypes;
  bool exceedVideoConstraintsIfNecessary;
}

/// Runtime capabilities detected on the active Android device and player view.
class PlatformPlaybackCapabilities {
  PlatformPlaybackCapabilities({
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

  bool supportsDecoderConfiguration;
  bool supportsAudioOffload;
  bool isCurrentAudioTrackOffloadSupported;
  bool isAudioOffloadGaplessSupported;
  bool isAudioOffloadSpeedChangeSupported;
  bool supportsWakeMode;
  bool supportsVideoTrackDisabling;
  bool supportsScrubbingMode;
  bool supportsVideoChangeFrameRateStrategy;
  bool supportsHandleAudioBecomingNoisy;
  bool supportsBufferingConfiguration;
  bool supportsNetworkRetryConfiguration;
  bool supportsQualityConstraints;
}

@HostApi()
abstract class AndroidVideoPlayerApi {
  void initialize();
  // Creates a new player using a platform view for rendering and returns its
  // ID.
  int createForPlatformView(CreationOptions options);
  // Creates a new player using a texture for rendering and returns its IDs.
  TexturePlayerIds createForTextureView(CreationOptions options);
  void dispose(int playerId);
  void setMixWithOthers(bool mixWithOthers);
  String getLookupKeyForAsset(String asset, String? packageName);
}

@HostApi()
abstract class VideoPlayerInstanceApi {
  /// Sets whether to automatically loop playback of the video.
  void setLooping(bool looping);

  /// Sets the volume, with 0.0 being muted and 1.0 being full volume.
  void setVolume(double volume);

  /// Sets the playback speed as a multiple of normal speed.
  void setPlaybackSpeed(double speed);

  /// Begins playback if the video is not currently playing.
  void play();

  /// Pauses playback if the video is currently playing.
  void pause();

  /// Seeks to the given playback position, in milliseconds.
  void seekTo(int position);

  /// Returns the current playback position, in milliseconds.
  int getCurrentPosition();

  /// Returns the current buffer position, in milliseconds.
  int getBufferedPosition();

  /// Gets the available audio tracks for the video.
  NativeAudioTrackData getAudioTracks();

  /// Selects which audio track is chosen for playback from its [groupIndex] and [trackIndex]
  void selectAudioTrack(int groupIndex, int trackIndex);

  /// Gets the available video tracks for the video.
  NativeVideoTrackData getVideoTracks();

  /// Selects which video track is chosen for playback from its [groupIndex] and [trackIndex].
  void selectVideoTrack(int groupIndex, int trackIndex);

  /// Enables automatic video quality selection, allowing the player to adaptively
  /// switch between available video tracks based on network conditions.
  void enableAutoVideoQuality();

  /// Gets the available embedded subtitle tracks for the video.
  NativeSubtitleTrackData getSubtitleTracks();

  /// Selects an embedded subtitle track from its [groupIndex] and [trackIndex].
  void selectSubtitleTrack(int groupIndex, int trackIndex);

  /// Disables embedded subtitle tracks.
  void disableSubtitleTracks();

  /// Gets the current audio equalizer state and support details.
  PlatformEqualizerState getEqualizerState();

  /// Enables or disables the native audio equalizer and returns updated state.
  PlatformEqualizerState setEqualizerEnabled(bool enabled);

  /// Selects a built-in equalizer preset by [presetIndex] and returns updated state.
  PlatformEqualizerState setEqualizerPreset(int presetIndex);

  /// Sets the gain in millibels for equalizer band [bandIndex] and returns updated state.
  PlatformEqualizerState setEqualizerBandLevel(int bandIndex, int levelMillibels);

  /// Sets the gain in millibels for all equalizer bands and returns updated state.
  PlatformEqualizerState setEqualizerBandLevels(List<int> levelsMillibels);

  /// Resets all equalizer band gains to zero millibels and returns updated state.
  PlatformEqualizerState resetEqualizer();

  /// Gets the current timeline window, live state, and DVR bounds.
  PlatformPlaybackWindow getPlaybackWindow();

  /// Seeks within the current playback or DVR window, translating from an
  /// optional origin window snapshot.
  void seekInPlaybackWindow(PlaybackWindowSeekRequest request);

  /// Seeks to the default live edge position of a dynamic live stream.
  void seekToLivePosition();

  /// Returns the actual Media3 feature support capabilities for this player.
  PlatformPlaybackCapabilities getPlaybackCapabilities();

  /// Sets the ExoPlayer CPU/Wi-Fi wake lock mode.
  void setWakeMode(PlatformWakeMode mode);

  /// Updates audio offload preferences.
  void setAudioOffloadPreferences(PlatformAudioOffloadPreferences preferences);

  /// Sets whether playback pauses when audio output becomes noisy.
  void setHandleAudioBecomingNoisy(bool enabled);

  /// Enables or disables video track decoding while keeping audio active.
  void setVideoTrackEnabled(bool enabled);

  /// Enables or disables Media3 scrubbing mode optimization.
  void setScrubbingModeEnabled(bool enabled);

  /// Updates Media3 scrubbing mode optimization parameters.
  void setScrubbingModeParameters(PlatformScrubbingModeParameters parameters);

  /// Sets display frame-rate matching strategy on supported surfaces.
  void setVideoChangeFrameRateStrategy(PlatformVideoFrameRateStrategy strategy);

  /// Applies adaptive video and audio quality constraints.
  void setQualityConstraints(PlatformQualityConstraints constraints);

  /// Clears adaptive quality and bitrate constraints.
  void clearQualityConstraints();
}

@EventChannelApi()
abstract class VideoEventChannel {
  PlatformVideoEvent videoEvents();
}
