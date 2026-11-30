// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.os.Build
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.DefaultAudioOffloadSupportProvider

/** Coordinates Equalizer <-> Audio Offload exclusivity rules. */
internal interface EqualizerOffloadBridge {
  fun isAudioOffloadRequired(): Boolean

  fun onEqualizerEnabledChanged(enabled: Boolean)
}

/**
 * Manages Media3 playback controls (wake mode, audio offload, noisy audio handling, video track
 * toggling, scrubbing mode, frame-rate switching, adaptive quality limits, and capability queries).
 */
@OptIn(UnstableApi::class)
internal class PlaybackControlController(
    private val player: ExoPlayer,
    options: VideoPlayerOptions,
    private val appContext: Context?,
    private val isTextureView: Boolean,
    private val callbacks: VideoPlayerCallbacks,
    private val onRequiredAudioOffloadToggled: (Boolean) -> Unit,
) : EqualizerOffloadBridge {

  private var requestedOffloadPreferences: PlatformAudioOffloadPreferences =
      options.audioOffloadPreferences
          ?: PlatformAudioOffloadPreferences(
              mode = PlatformAudioOffloadMode.DISABLED,
              isGaplessSupportRequired = false,
              isSpeedChangeSupportRequired = false,
          )
  private var equalizerSuspendsOffload: Boolean = false
  private var isVideoTrackEnabled: Boolean = true
  private var lastPublishedCapabilities: PlatformPlaybackCapabilities? = null
  private var lastPublishedVideoEnabled: Boolean? = null
  private var disposed: Boolean = false

  fun attach() {
    if (disposed) {
      return
    }
    publishCapabilitiesIfChanged()
    publishVideoEnabledIfChanged()
  }

  fun onTracksChanged() {
    if (!disposed) {
      val videoSelected =
          !player.trackSelectionParameters.disabledTrackTypes.contains(C.TRACK_TYPE_VIDEO)
      isVideoTrackEnabled = videoSelected
      publishVideoEnabledIfChanged()
      publishCapabilitiesIfChanged()
    }
  }

  fun getCapabilities(): PlatformPlaybackCapabilities {
    val supportsOffload = Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q
    var trackOffloadSupported = false
    var offloadGaplessSupported = false
    var offloadSpeedSupported = false

    if (supportsOffload && appContext != null) {
      val audioFormat = findSelectedAudioFormat()
      if (audioFormat != null && !audioFormat.sampleMimeType.isNullOrEmpty()) {
        try {
          val offloadSupport =
              DefaultAudioOffloadSupportProvider(appContext)
                  .getAudioOffloadSupport(audioFormat, player.audioAttributes)
          trackOffloadSupported = offloadSupport.isFormatSupported
          offloadGaplessSupported = offloadSupport.isGaplessSupported
          offloadSpeedSupported = offloadSupport.isSpeedChangeSupported
        } catch (_: RuntimeException) {
          // Device or Robolectric test environment does not expose AudioTrack offload queries.
        }
      }
    }

    return PlatformPlaybackCapabilities(
        supportsDecoderConfiguration = true,
        supportsAudioOffload = supportsOffload,
        isCurrentAudioTrackOffloadSupported = trackOffloadSupported,
        isAudioOffloadGaplessSupported = offloadGaplessSupported,
        isAudioOffloadSpeedChangeSupported = offloadSpeedSupported,
        supportsWakeMode = appContext != null && PlayerConfigurationSupport.hasWakeLockPermission(appContext),
        supportsVideoTrackDisabling = true,
        supportsScrubbingMode = true,
        supportsVideoChangeFrameRateStrategy =
            PlayerConfigurationSupport.supportsVideoChangeFrameRateStrategy(isTextureView),
        supportsHandleAudioBecomingNoisy = true,
        supportsBufferingConfiguration = true,
        supportsNetworkRetryConfiguration = true,
        supportsQualityConstraints = true,
    )
  }

  override fun isAudioOffloadRequired(): Boolean {
    return requestedOffloadPreferences.mode == PlatformAudioOffloadMode.REQUIRED
  }

  override fun onEqualizerEnabledChanged(enabled: Boolean) {
    if (disposed) {
      return
    }
    if (equalizerSuspendsOffload != enabled) {
      equalizerSuspendsOffload = enabled
      if (requestedOffloadPreferences.mode == PlatformAudioOffloadMode.ENABLED) {
        applyEffectiveAudioOffloadPreferences()
      }
    }
  }

  fun isVideoTrackCurrentlyEnabled(): Boolean = isVideoTrackEnabled

  fun onVideoTrackExplicitlyEnabled() {
    if (!isVideoTrackEnabled) {
      isVideoTrackEnabled = true
      publishVideoEnabledIfChanged()
    }
  }

  fun setWakeMode(mode: PlatformWakeMode) {
    if (mode != PlatformWakeMode.NONE &&
        (appContext == null || !PlayerConfigurationSupport.hasWakeLockPermission(appContext))) {
      throw FlutterError(
          "missing_permission",
          "Android WAKE_LOCK permission is required to enable wake mode.",
          null)
    }
    player.setWakeMode(PlayerConfigurationSupport.toMedia3WakeMode(mode))
  }

  fun setAudioOffloadPreferences(preferences: PlatformAudioOffloadPreferences) {
    if (preferences.mode == PlatformAudioOffloadMode.REQUIRED &&
        Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
      throw FlutterError(
          "unsupported_operation",
          "Audio offload mode 'required' requires Android 10 (API 29) or higher.",
          null)
    }
    requestedOffloadPreferences = preferences
    if (preferences.mode == PlatformAudioOffloadMode.REQUIRED) {
      equalizerSuspendsOffload = false
      onRequiredAudioOffloadToggled(true)
    } else {
      onRequiredAudioOffloadToggled(false)
    }
    applyEffectiveAudioOffloadPreferences()
    publishCapabilitiesIfChanged()
  }

  fun setHandleAudioBecomingNoisy(enabled: Boolean) {
    player.setHandleAudioBecomingNoisy(enabled)
  }

  fun setVideoTrackEnabled(enabled: Boolean) {
    isVideoTrackEnabled = enabled
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      builder.setTrackTypeDisabled(C.TRACK_TYPE_VIDEO, !enabled)
    }
    publishVideoEnabledIfChanged()
  }

  fun setScrubbingModeEnabled(enabled: Boolean) {
    player.isScrubbingModeEnabled = enabled
  }

  fun setScrubbingModeParameters(parameters: PlatformScrubbingModeParameters) {
    player.setScrubbingModeParameters(
        PlayerConfigurationSupport.toMedia3ScrubbingParameters(parameters))
  }

  fun setVideoChangeFrameRateStrategy(strategy: PlatformVideoFrameRateStrategy) {
    if (strategy != PlatformVideoFrameRateStrategy.OFF &&
        !PlayerConfigurationSupport.supportsVideoChangeFrameRateStrategy(isTextureView)) {
      throw FlutterError(
          "unsupported_operation",
          "Video frame rate switching requires PlatformView on Android 11 (API 30) or higher.",
          null)
    }
    player.videoChangeFrameRateStrategy =
        PlayerConfigurationSupport.toMedia3FrameRateStrategy(strategy)
  }

  fun setQualityConstraints(constraints: PlatformQualityConstraints) {
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      PlayerConfigurationSupport.applyQualityConstraintsToBuilder(
          builder, constraints, clearOverrides = true)
    }
  }

  fun clearQualityConstraints() {
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      PlayerConfigurationSupport.clearQualityConstraintsOnBuilder(builder)
    }
  }

  fun dispose() {
    disposed = true
  }

  private fun applyEffectiveAudioOffloadPreferences() {
    val effectivePrefs =
        if (equalizerSuspendsOffload &&
            requestedOffloadPreferences.mode == PlatformAudioOffloadMode.ENABLED) {
          PlatformAudioOffloadPreferences(
              mode = PlatformAudioOffloadMode.DISABLED,
              isGaplessSupportRequired = requestedOffloadPreferences.isGaplessSupportRequired,
              isSpeedChangeSupportRequired =
                  requestedOffloadPreferences.isSpeedChangeSupportRequired,
          )
        } else {
          requestedOffloadPreferences
        }
    val media3Prefs = PlayerConfigurationSupport.toMedia3AudioOffloadPreferences(effectivePrefs)
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      builder.setAudioOffloadPreferences(media3Prefs)
    }
  }

  private fun findSelectedAudioFormat(): Format? {
    for (group in player.currentTracks.groups) {
      if (group.type == C.TRACK_TYPE_AUDIO && group.isSelected) {
        for (i in 0 until group.length) {
          if (group.isTrackSelected(i)) {
            return group.getTrackFormat(i)
          }
        }
      }
    }
    return player.audioFormat
  }

  private fun publishCapabilitiesIfChanged() {
    if (disposed) {
      return
    }
    val next = getCapabilities()
    if (next != lastPublishedCapabilities) {
      lastPublishedCapabilities = next
      callbacks.onPlaybackCapabilitiesChanged(next)
    }
  }

  private fun publishVideoEnabledIfChanged() {
    if (disposed) {
      return
    }
    if (lastPublishedVideoEnabled != isVideoTrackEnabled) {
      lastPublishedVideoEnabled = isVideoTrackEnabled
      callbacks.onVideoTrackEnabledChanged(isVideoTrackEnabled)
    }
  }
}
