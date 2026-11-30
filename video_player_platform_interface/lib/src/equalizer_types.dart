// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Describes a single frequency band of a native audio equalizer.
@immutable
class VideoEqualizerBand {
  /// Constructs a [VideoEqualizerBand].
  const VideoEqualizerBand({
    required this.index,
    required this.centerFrequencyMillihertz,
    required this.minFrequencyMillihertz,
    required this.maxFrequencyMillihertz,
    required this.levelMillibels,
  });

  /// Zero-based index of this band within the equalizer.
  final int index;

  /// Center frequency of this band in millihertz.
  final int centerFrequencyMillihertz;

  /// Lower bound of the frequency range handled by this band in millihertz.
  final int minFrequencyMillihertz;

  /// Upper bound of the frequency range handled by this band in millihertz.
  final int maxFrequencyMillihertz;

  /// Current gain level applied to this band in millibels.
  final int levelMillibels;

  /// Center frequency of this band in hertz.
  double get centerFrequencyHz => centerFrequencyMillihertz / 1000.0;

  /// Current gain level applied to this band in decibels.
  double get levelDecibels => levelMillibels / 100.0;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoEqualizerBand &&
            runtimeType == other.runtimeType &&
            index == other.index &&
            centerFrequencyMillihertz == other.centerFrequencyMillihertz &&
            minFrequencyMillihertz == other.minFrequencyMillihertz &&
            maxFrequencyMillihertz == other.maxFrequencyMillihertz &&
            levelMillibels == other.levelMillibels;
  }

  @override
  int get hashCode => Object.hash(
    index,
    centerFrequencyMillihertz,
    minFrequencyMillihertz,
    maxFrequencyMillihertz,
    levelMillibels,
  );

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoEqualizerBand')}('
      'index: $index, '
      'centerFrequencyMillihertz: $centerFrequencyMillihertz, '
      'minFrequencyMillihertz: $minFrequencyMillihertz, '
      'maxFrequencyMillihertz: $maxFrequencyMillihertz, '
      'levelMillibels: $levelMillibels)';
}

/// Describes a built-in equalizer preset exposed by the native audio effect.
@immutable
class VideoEqualizerPreset {
  /// Constructs a [VideoEqualizerPreset].
  const VideoEqualizerPreset({required this.index, required this.name});

  /// Zero-based index of the preset on the native equalizer.
  final int index;

  /// Human-readable name of the preset.
  final String name;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoEqualizerPreset &&
            runtimeType == other.runtimeType &&
            index == other.index &&
            name == other.name;
  }

  @override
  int get hashCode => Object.hash(index, name);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoEqualizerPreset')}('
      'index: $index, '
      'name: $name)';
}

/// Represents the current support, control, and configuration of the native
/// audio equalizer attached to a player's audio session.
@immutable
class VideoEqualizerState {
  /// Constructs a [VideoEqualizerState].
  const VideoEqualizerState({
    required this.isSupported,
    required this.hasControl,
    required this.isEnabled,
    this.audioSessionId,
    required this.minLevelMillibels,
    required this.maxLevelMillibels,
    required this.bands,
    required this.presets,
    this.currentPresetIndex,
    this.isBlockedByAudioOffload = false,
  });

  /// Returns an instance representing an unsupported or unattached equalizer.
  const VideoEqualizerState.unsupported({this.audioSessionId})
    : isSupported = false,
      hasControl = false,
      isEnabled = false,
      minLevelMillibels = 0,
      maxLevelMillibels = 0,
      bands = const <VideoEqualizerBand>[],
      presets = const <VideoEqualizerPreset>[],
      currentPresetIndex = null,
      isBlockedByAudioOffload = false;

  /// Whether an equalizer audio effect is actually supported for this device
  /// and current audio session.
  final bool isSupported;

  /// Whether this player currently owns control over the native equalizer.
  ///
  /// Control can be temporarily lost when another audio effect or application
  /// with higher priority takes ownership of the audio session effect.
  final bool hasControl;

  /// Whether the equalizer effect is currently enabled.
  final bool isEnabled;

  /// The native audio session identifier bound to the equalizer, if known.
  final int? audioSessionId;

  /// Minimum supported band gain level in millibels.
  final int minLevelMillibels;

  /// Maximum supported band gain level in millibels.
  final int maxLevelMillibels;

  /// Available frequency bands and their current gain levels.
  final List<VideoEqualizerBand> bands;

  /// Built-in equalizer presets reported by the platform.
  final List<VideoEqualizerPreset> presets;

  /// Index of the active preset, or `null` when custom band levels are active.
  final int? currentPresetIndex;

  /// Whether enabling the equalizer is currently blocked because
  /// [VideoAudioOffloadMode.required] is active.
  final bool isBlockedByAudioOffload;

  /// Whether the equalizer is supported, unblocked, has control, and exposes bands.
  bool get isAvailable =>
      !isBlockedByAudioOffload && isSupported && hasControl && bands.isNotEmpty;

  /// Whether the equalizer is using custom band levels rather than a preset.
  bool get isCustom => isSupported && currentPresetIndex == null;

  /// Minimum supported band gain level in decibels.
  double get minLevelDecibels => minLevelMillibels / 100.0;

  /// Maximum supported band gain level in decibels.
  double get maxLevelDecibels => maxLevelMillibels / 100.0;

  /// The currently active [VideoEqualizerPreset], or `null` when custom.
  VideoEqualizerPreset? get currentPreset {
    final int? targetIndex = currentPresetIndex;
    if (targetIndex == null) {
      return null;
    }
    for (final preset in presets) {
      if (preset.index == targetIndex) {
        return preset;
      }
    }
    return null;
  }

  /// Returns a copy of this state with the provided fields replaced.
  VideoEqualizerState copyWith({
    bool? isSupported,
    bool? hasControl,
    bool? isEnabled,
    int? audioSessionId,
    bool clearAudioSessionId = false,
    int? minLevelMillibels,
    int? maxLevelMillibels,
    List<VideoEqualizerBand>? bands,
    List<VideoEqualizerPreset>? presets,
    int? currentPresetIndex,
    bool clearCurrentPreset = false,
    bool? isBlockedByAudioOffload,
  }) {
    return VideoEqualizerState(
      isSupported: isSupported ?? this.isSupported,
      hasControl: hasControl ?? this.hasControl,
      isEnabled: isEnabled ?? this.isEnabled,
      audioSessionId: clearAudioSessionId
          ? null
          : (audioSessionId ?? this.audioSessionId),
      minLevelMillibels: minLevelMillibels ?? this.minLevelMillibels,
      maxLevelMillibels: maxLevelMillibels ?? this.maxLevelMillibels,
      bands: bands ?? this.bands,
      presets: presets ?? this.presets,
      currentPresetIndex: clearCurrentPreset
          ? null
          : (currentPresetIndex ?? this.currentPresetIndex),
      isBlockedByAudioOffload:
          isBlockedByAudioOffload ?? this.isBlockedByAudioOffload,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoEqualizerState &&
            runtimeType == other.runtimeType &&
            isSupported == other.isSupported &&
            hasControl == other.hasControl &&
            isEnabled == other.isEnabled &&
            audioSessionId == other.audioSessionId &&
            minLevelMillibels == other.minLevelMillibels &&
            maxLevelMillibels == other.maxLevelMillibels &&
            listEquals(bands, other.bands) &&
            listEquals(presets, other.presets) &&
            currentPresetIndex == other.currentPresetIndex &&
            isBlockedByAudioOffload == other.isBlockedByAudioOffload;
  }

  @override
  int get hashCode => Object.hash(
    isSupported,
    hasControl,
    isEnabled,
    audioSessionId,
    minLevelMillibels,
    maxLevelMillibels,
    Object.hashAll(bands),
    Object.hashAll(presets),
    currentPresetIndex,
    isBlockedByAudioOffload,
  );

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoEqualizerState')}('
      'isSupported: $isSupported, '
      'hasControl: $hasControl, '
      'isEnabled: $isEnabled, '
      'audioSessionId: $audioSessionId, '
      'minLevelMillibels: $minLevelMillibels, '
      'maxLevelMillibels: $maxLevelMillibels, '
      'bands: $bands, '
      'presets: $presets, '
      'currentPresetIndex: $currentPresetIndex, '
      'isBlockedByAudioOffload: $isBlockedByAudioOffload)';
}
