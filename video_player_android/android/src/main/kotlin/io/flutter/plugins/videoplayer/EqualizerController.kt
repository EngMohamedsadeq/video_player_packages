// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.media.audiofx.AudioEffect
import android.media.audiofx.Equalizer
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer

/**
 * Manages an Android [Equalizer] audio effect lazily bound to the active [ExoPlayer] audio
 * session. Native [AudioEffect] instances are allocated only while enabled (or briefly probed when
 * capabilities are inspected) and released whenever disabled or blocked by mandatory audio offload.
 */
@OptIn(UnstableApi::class)
internal class EqualizerController(
    private val player: ExoPlayer,
    private val onStateChanged: (PlatformEqualizerState) -> Unit,
    private val offloadBridge: EqualizerOffloadBridge? = null,
) {
  private data class CachedCapabilities(
      val bands: List<PlatformEqualizerBand>,
      val presets: List<PlatformEqualizerPreset>,
      val minLevelMillibels: Int,
      val maxLevelMillibels: Int,
  )

  private var effect: Equalizer? = null
  private var boundSessionId: Int = C.AUDIO_SESSION_ID_UNSET
  private var hasControl: Boolean = true
  private var desiredEnabled: Boolean = false
  private var desiredPresetIndex: Int? = null
  private var desiredCustomBandLevels: List<Int>? = null
  private var cachedCapabilities: CachedCapabilities? = null
  private var lastPublishedState: PlatformEqualizerState? = null
  private var probeFailedOnSession: Boolean = false
  private var disposed: Boolean = false

  private val deviceSupportsEqualizer: Boolean by lazy { queryDeviceEqualizerSupport() }

  fun attach() {
    rebindIfNeeded(forcePublish = true)
  }

  fun onAudioSessionIdChanged(audioSessionId: Int) {
    if (!disposed) {
      rebindIfNeeded(explicitSessionId = audioSessionId, forcePublish = false)
    }
  }

  fun onTracksChanged() {
    if (!disposed) {
      rebindIfNeeded(forcePublish = false)
    }
  }

  fun onRequiredAudioOffloadChanged(required: Boolean) {
    if (disposed) {
      return
    }
    if (required && desiredEnabled) {
      desiredEnabled = false
      releaseEffect()
    }
    publishState()
  }

  fun getState(): PlatformEqualizerState {
    if (disposed) {
      return unsupportedState()
    }
    rebindIfNeeded(forcePublish = false)
    ensureCapabilitiesProbedIfReady()
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun setEnabled(enabled: Boolean): PlatformEqualizerState {
    if (disposed) {
      throw FlutterError("equalizer_disposed", "The video player has been disposed.", null)
    }
    rebindIfNeeded(forcePublish = false)
    if (enabled && offloadBridge?.isAudioOffloadRequired() == true) {
      throw FlutterError(
          "equalizer_offload_conflict",
          "Cannot enable audio equalizer while audio offload mode is set to required.",
          null)
    }

    if (!enabled) {
      desiredEnabled = false
      releaseEffect()
      offloadBridge?.onEqualizerEnabledChanged(false)
      return syncAndReturnCurrentState(emitEvent = false)
    }

    if (boundSessionId <= 0) {
      throw FlutterError(
          "equalizer_unavailable",
          "Audio equalizer is not available for the active media or audio session.",
          null)
    }

    desiredEnabled = true
    offloadBridge?.onEqualizerEnabledChanged(true)
    val equalizer =
        ensureActiveEffect()
            ?: run {
              desiredEnabled = false
              offloadBridge?.onEqualizerEnabledChanged(false)
              throw FlutterError(
                  "equalizer_unavailable",
                  "Audio equalizer is not supported on this device or audio session.",
                  null)
            }

    if (!hasControl) {
      desiredEnabled = false
      releaseEffect()
      offloadBridge?.onEqualizerEnabledChanged(false)
      throw FlutterError(
          "equalizer_no_control",
          "Another audio effect owns control of the audio session equalizer.",
          null)
    }

    try {
      applyDesiredSettings(equalizer, targetEnabled = true)
    } catch (error: FlutterError) {
      desiredEnabled = false
      releaseEffect()
      offloadBridge?.onEqualizerEnabledChanged(false)
      throw error
    } catch (error: RuntimeException) {
      desiredEnabled = false
      releaseEffect()
      offloadBridge?.onEqualizerEnabledChanged(false)
      throw FlutterError(
          "equalizer_error",
          "Failed to enable audio equalizer: ${error.message}",
          null)
    }
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun setPreset(presetIndex: Int): PlatformEqualizerState {
    val capabilities = requireAvailableCapabilities()
    val presetCount = capabilities.presets.size
    if (presetIndex !in 0 until presetCount) {
      throw IllegalArgumentException(
          "Equalizer preset index $presetIndex is out of bounds (available: $presetCount)")
    }
    desiredPresetIndex = presetIndex
    desiredCustomBandLevels = null

    val activeEffect = effect
    if (desiredEnabled && activeEffect != null) {
      if (!hasControl) {
        throw FlutterError(
            "equalizer_no_control",
            "Another audio effect owns control of the audio session equalizer.",
            null)
      }
      try {
        activeEffect.usePreset(presetIndex.toShort())
        cacheCapabilitiesFromEffect(activeEffect)
      } catch (error: RuntimeException) {
        throw FlutterError(
            "equalizer_error",
            "Failed to apply equalizer preset $presetIndex: ${error.message}",
            null)
      }
    }
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun setBandLevel(bandIndex: Int, levelMillibels: Int): PlatformEqualizerState {
    val capabilities = requireAvailableCapabilities()
    val bandCount = capabilities.bands.size
    if (bandIndex !in 0 until bandCount) {
      throw IllegalArgumentException(
          "Equalizer band index $bandIndex is out of bounds (available: $bandCount)")
    }
    val clampedLevel =
        levelMillibels.coerceIn(capabilities.minLevelMillibels, capabilities.maxLevelMillibels)

    val activeEffect = effect
    if (desiredEnabled && activeEffect != null) {
      if (!hasControl) {
        throw FlutterError(
            "equalizer_no_control",
            "Another audio effect owns control of the audio session equalizer.",
            null)
      }
      try {
        val updatedLevels =
            MutableList(bandCount) { index ->
              if (index == bandIndex) clampedLevel
              else activeEffect.getBandLevel(index.toShort()).toInt()
            }
        activeEffect.setBandLevel(bandIndex.toShort(), clampedLevel.toShort())
        desiredPresetIndex = null
        desiredCustomBandLevels = updatedLevels
      } catch (error: RuntimeException) {
        throw FlutterError(
            "equalizer_error",
            "Failed to set equalizer band $bandIndex level: ${error.message}",
            null)
      }
    } else {
      val baseLevels = resolveDesiredBandLevels(capabilities)
      val updatedLevels =
          MutableList(bandCount) { index ->
            if (index == bandIndex) clampedLevel else baseLevels[index]
          }
      desiredPresetIndex = null
      desiredCustomBandLevels = updatedLevels
    }
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun setBandLevels(levelsMillibels: List<Int>): PlatformEqualizerState {
    val capabilities = requireAvailableCapabilities()
    val bandCount = capabilities.bands.size
    if (levelsMillibels.size != bandCount) {
      throw IllegalArgumentException(
          "Expected $bandCount equalizer band levels, received ${levelsMillibels.size}")
    }
    val clampedLevels =
        levelsMillibels.map {
          it.coerceIn(capabilities.minLevelMillibels, capabilities.maxLevelMillibels)
        }

    val activeEffect = effect
    if (desiredEnabled && activeEffect != null) {
      if (!hasControl) {
        throw FlutterError(
            "equalizer_no_control",
            "Another audio effect owns control of the audio session equalizer.",
            null)
      }
      try {
        clampedLevels.forEachIndexed { index, level ->
          activeEffect.setBandLevel(index.toShort(), level.toShort())
        }
      } catch (error: RuntimeException) {
        throw FlutterError(
            "equalizer_error",
            "Failed to apply custom equalizer band levels: ${error.message}",
            null)
      }
    }
    desiredPresetIndex = null
    desiredCustomBandLevels = clampedLevels
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun reset(): PlatformEqualizerState {
    val capabilities = requireAvailableCapabilities()
    val flatLevels = List(capabilities.bands.size) { 0 }

    val activeEffect = effect
    if (desiredEnabled && activeEffect != null) {
      if (!hasControl) {
        throw FlutterError(
            "equalizer_no_control",
            "Another audio effect owns control of the audio session equalizer.",
            null)
      }
      try {
        for (band in flatLevels.indices) {
          activeEffect.setBandLevel(band.toShort(), 0.toShort())
        }
      } catch (error: RuntimeException) {
        throw FlutterError(
            "equalizer_error", "Failed to reset equalizer bands: ${error.message}", null)
      }
    }
    desiredPresetIndex = null
    desiredCustomBandLevels = flatLevels
    return syncAndReturnCurrentState(emitEvent = false)
  }

  fun dispose() {
    disposed = true
    desiredEnabled = false
    releaseEffect()
    boundSessionId = C.AUDIO_SESSION_ID_UNSET
    hasControl = true
    cachedCapabilities = null
    lastPublishedState = null
  }

  private fun rebindIfNeeded(explicitSessionId: Int? = null, forcePublish: Boolean) {
    if (disposed) {
      return
    }
    val hasSelectedAudioTrack = player.currentTracks.isTypeSelected(C.TRACK_TYPE_AUDIO)
    val rawSessionId = explicitSessionId ?: player.audioSessionId
    val nextSessionId =
        if (hasSelectedAudioTrack && rawSessionId > 0) rawSessionId else C.AUDIO_SESSION_ID_UNSET

    if (nextSessionId != boundSessionId) {
      releaseEffect()
      boundSessionId = nextSessionId
      probeFailedOnSession = false
      hasControl = nextSessionId > 0

      if (desiredEnabled &&
          boundSessionId > 0 &&
          deviceSupportsEqualizer &&
          offloadBridge?.isAudioOffloadRequired() != true) {
        val created = ensureActiveEffect()
        if (created != null && hasControl) {
          offloadBridge?.onEqualizerEnabledChanged(true)
          try {
            applyDesiredSettings(created, targetEnabled = true)
          } catch (_: RuntimeException) {
            // Transient HAL error reflected in buildCurrentState().
          }
        } else {
          releaseEffect()
          offloadBridge?.onEqualizerEnabledChanged(false)
        }
      } else if (desiredEnabled) {
        offloadBridge?.onEqualizerEnabledChanged(false)
      }
      publishState()
      return
    }

    if (desiredEnabled &&
        boundSessionId > 0 &&
        effect == null &&
        deviceSupportsEqualizer &&
        offloadBridge?.isAudioOffloadRequired() != true) {
      val created = ensureActiveEffect()
      if (created != null && hasControl) {
        offloadBridge?.onEqualizerEnabledChanged(true)
        try {
          applyDesiredSettings(created, targetEnabled = true)
        } catch (_: RuntimeException) {
          // Transient HAL error reflected in buildCurrentState().
        }
      } else {
        releaseEffect()
        offloadBridge?.onEqualizerEnabledChanged(false)
      }
      publishState()
      return
    }

    if (forcePublish) {
      publishState()
    }
  }

  private fun ensureCapabilitiesProbedIfReady() {
    if (cachedCapabilities != null ||
        probeFailedOnSession ||
        boundSessionId <= 0 ||
        !deviceSupportsEqualizer) {
      return
    }
    if (effect != null) {
      cacheCapabilitiesFromEffect(effect!!)
      return
    }
    val probed = createRawEqualizer(boundSessionId, attachListeners = false)
    if (probed == null) {
      probeFailedOnSession = true
      return
    }
    try {
      hasControl = probed.hasControl()
      cacheCapabilitiesFromEffect(probed)
    } catch (_: RuntimeException) {
      probeFailedOnSession = true
    } finally {
      safeRelease(probed)
    }
  }

  private fun ensureActiveEffect(): Equalizer? {
    effect?.let { return it }
    if (boundSessionId <= 0 || !deviceSupportsEqualizer) {
      return null
    }
    val created = createRawEqualizer(boundSessionId, attachListeners = true) ?: return null
    effect = created
    cacheCapabilitiesFromEffect(created)
    hasControl =
        try {
          created.hasControl()
        } catch (_: RuntimeException) {
          false
        }
    return created
  }

  private fun createRawEqualizer(sessionId: Int, attachListeners: Boolean): Equalizer? {
    return try {
      Equalizer(0, sessionId).also { equalizer ->
        if (equalizer.numberOfBands <= 0) {
          equalizer.release()
          return null
        }
        if (attachListeners) {
          equalizer.setControlStatusListener { _, controlGranted ->
            if (!disposed && effect === equalizer) {
              hasControl = controlGranted
              if (controlGranted && desiredEnabled) {
                try {
                  applyDesiredSettings(equalizer, targetEnabled = true)
                } catch (_: RuntimeException) {
                  // Reflected in buildCurrentState().
                }
              }
              publishState()
            }
          }
          equalizer.setEnableStatusListener { _, _ ->
            if (!disposed && effect === equalizer) {
              publishState()
            }
          }
        }
      }
    } catch (_: RuntimeException) {
      null
    }
  }

  private fun cacheCapabilitiesFromEffect(equalizer: Equalizer) {
    try {
      val bandCount = equalizer.numberOfBands.toInt()
      if (bandCount <= 0) {
        return
      }
      val range = equalizer.bandLevelRange
      val minLevel = range[0].toInt()
      val maxLevel = range[1].toInt()
      val bands =
          List(bandCount) { index ->
            val band = index.toShort()
            val freqRange = equalizer.getBandFreqRange(band)
            PlatformEqualizerBand(
                index = index.toLong(),
                centerFrequencyMillihertz = equalizer.getCenterFreq(band).toLong(),
                minFrequencyMillihertz = freqRange[0].toLong(),
                maxFrequencyMillihertz = freqRange[1].toLong(),
                levelMillibels = equalizer.getBandLevel(band).toLong(),
            )
          }
      val presetCount = equalizer.numberOfPresets.toInt()
      val presets =
          List(presetCount) { index ->
            PlatformEqualizerPreset(
                index = index.toLong(),
                name = equalizer.getPresetName(index.toShort()),
            )
          }
      cachedCapabilities = CachedCapabilities(bands, presets, minLevel, maxLevel)
      probeFailedOnSession = false
    } catch (_: RuntimeException) {
      // Leave cachedCapabilities unchanged if transient read fails.
    }
  }

  private fun applyDesiredSettings(equalizer: Equalizer, targetEnabled: Boolean) {
    val bandCount = equalizer.numberOfBands.toInt()
    if (bandCount <= 0) {
      return
    }
    val preset = desiredPresetIndex
    val customLevels = desiredCustomBandLevels
    if (preset != null && preset in 0 until equalizer.numberOfPresets.toInt()) {
      equalizer.usePreset(preset.toShort())
    } else if (customLevels != null && customLevels.size == bandCount) {
      val range = equalizer.bandLevelRange
      val minLevel = range[0].toInt()
      val maxLevel = range[1].toInt()
      customLevels.forEachIndexed { band, level ->
        equalizer.setBandLevel(band.toShort(), level.coerceIn(minLevel, maxLevel).toShort())
      }
    }
    if (equalizer.enabled != targetEnabled) {
      val status = equalizer.setEnabled(targetEnabled)
      if (status != AudioEffect.SUCCESS) {
        throw FlutterError(
            "equalizer_error",
            "Failed to ${if (targetEnabled) "enable" else "disable"} audio equalizer (status=$status).",
            null)
      }
    }
  }

  private fun requireAvailableCapabilities(): CachedCapabilities {
    if (disposed) {
      throw FlutterError("equalizer_disposed", "The video player has been disposed.", null)
    }
    rebindIfNeeded(forcePublish = false)
    ensureCapabilitiesProbedIfReady()
    if (boundSessionId <= 0 || !deviceSupportsEqualizer || probeFailedOnSession) {
      throw FlutterError(
          "equalizer_unavailable",
          "Audio equalizer is not available for the active media or audio session.",
          null)
    }
    return cachedCapabilities
        ?: throw FlutterError(
            "equalizer_unavailable",
            "Audio equalizer is not available for the active media or audio session.",
            null)
  }

  private fun resolveDesiredBandLevels(capabilities: CachedCapabilities): List<Int> {
    val bandCount = capabilities.bands.size
    val custom = desiredCustomBandLevels
    if (custom != null && custom.size == bandCount) {
      return custom
    }
    return capabilities.bands.map { it.levelMillibels.toInt() }
  }

  private fun buildCurrentState(): PlatformEqualizerState {
    val sessionId = if (boundSessionId > 0) boundSessionId.toLong() else null
    val blockedByOffload = offloadBridge?.isAudioOffloadRequired() == true
    if (disposed || sessionId == null || !deviceSupportsEqualizer || probeFailedOnSession) {
      return unsupportedState(audioSessionId = sessionId, blockedByOffload = blockedByOffload)
    }

    val equalizer = effect
    if (equalizer != null) {
      return try {
        val bandCount = equalizer.numberOfBands.toInt()
        if (bandCount <= 0) {
          return unsupportedState(audioSessionId = sessionId, blockedByOffload = blockedByOffload)
        }
        val range = equalizer.bandLevelRange
        val minLevel = range[0].toLong()
        val maxLevel = range[1].toLong()
        val bands =
            List(bandCount) { index ->
              val band = index.toShort()
              val freqRange = equalizer.getBandFreqRange(band)
              PlatformEqualizerBand(
                  index = index.toLong(),
                  centerFrequencyMillihertz = equalizer.getCenterFreq(band).toLong(),
                  minFrequencyMillihertz = freqRange[0].toLong(),
                  maxFrequencyMillihertz = freqRange[1].toLong(),
                  levelMillibels = equalizer.getBandLevel(band).toLong(),
              )
            }
        val presetCount = equalizer.numberOfPresets.toInt()
        val presets =
            List(presetCount) { index ->
              PlatformEqualizerPreset(
                  index = index.toLong(),
                  name = equalizer.getPresetName(index.toShort()),
              )
            }
        val rawPreset = equalizer.currentPreset.toInt()
        val currentPreset =
            if (rawPreset in 0 until presetCount && desiredCustomBandLevels == null) {
              rawPreset.toLong()
            } else {
              desiredPresetIndex?.toLong()
            }
        val control = equalizer.hasControl()
        hasControl = control
        PlatformEqualizerState(
            isSupported = true,
            hasControl = control,
            isEnabled = equalizer.enabled,
            audioSessionId = sessionId,
            minLevelMillibels = minLevel,
            maxLevelMillibels = maxLevel,
            bands = bands,
            presets = presets,
            currentPresetIndex = currentPreset,
            isBlockedByAudioOffload = blockedByOffload,
        )
      } catch (_: RuntimeException) {
        unsupportedState(audioSessionId = sessionId, blockedByOffload = blockedByOffload)
      }
    }

    val caps = cachedCapabilities
    if (caps == null) {
      return PlatformEqualizerState(
          isSupported = true,
          hasControl = hasControl,
          isEnabled = false,
          audioSessionId = sessionId,
          minLevelMillibels = 0L,
          maxLevelMillibels = 0L,
          bands = emptyList(),
          presets = emptyList(),
          currentPresetIndex = desiredPresetIndex?.toLong(),
          isBlockedByAudioOffload = blockedByOffload,
      )
    }

    val customLevels = desiredCustomBandLevels
    val resolvedBands =
        caps.bands.mapIndexed { index, band ->
          val level =
              if (customLevels != null && index < customLevels.size) {
                customLevels[index].toLong()
              } else {
                band.levelMillibels
              }
          PlatformEqualizerBand(
              index = band.index,
              centerFrequencyMillihertz = band.centerFrequencyMillihertz,
              minFrequencyMillihertz = band.minFrequencyMillihertz,
              maxFrequencyMillihertz = band.maxFrequencyMillihertz,
              levelMillibels = level,
          )
        }
    return PlatformEqualizerState(
        isSupported = true,
        hasControl = hasControl,
        isEnabled = false,
        audioSessionId = sessionId,
        minLevelMillibels = caps.minLevelMillibels.toLong(),
        maxLevelMillibels = caps.maxLevelMillibels.toLong(),
        bands = resolvedBands,
        presets = caps.presets,
        currentPresetIndex = desiredPresetIndex?.toLong(),
        isBlockedByAudioOffload = blockedByOffload,
    )
  }

  private fun syncAndReturnCurrentState(emitEvent: Boolean): PlatformEqualizerState {
    val next = buildCurrentState()
    if (emitEvent) {
      if (next != lastPublishedState) {
        lastPublishedState = next
        onStateChanged(next)
      }
    } else {
      lastPublishedState = next
    }
    return next
  }

  private fun publishState() {
    if (!disposed) {
      syncAndReturnCurrentState(emitEvent = true)
    }
  }

  private fun releaseEffect() {
    val current = effect ?: return
    effect = null
    safeRelease(current)
  }

  private fun safeRelease(target: Equalizer) {
    try {
      target.setControlStatusListener(null)
      target.setEnableStatusListener(null)
    } catch (_: RuntimeException) {
      // Best-effort listener cleanup before release.
    }
    try {
      target.release()
    } catch (_: RuntimeException) {
      // Ignore release errors when the audio session has already been torn down.
    }
  }

  private companion object {
    fun unsupportedState(
        audioSessionId: Long? = null,
        blockedByOffload: Boolean = false,
    ): PlatformEqualizerState {
      return PlatformEqualizerState(
          isSupported = false,
          hasControl = false,
          isEnabled = false,
          audioSessionId = audioSessionId,
          minLevelMillibels = 0L,
          maxLevelMillibels = 0L,
          bands = emptyList(),
          presets = emptyList(),
          currentPresetIndex = null,
          isBlockedByAudioOffload = blockedByOffload,
      )
    }

    fun queryDeviceEqualizerSupport(): Boolean {
      return try {
        val effects = AudioEffect.queryEffects()
        // If queryEffects() returns null on an OEM/test environment, fall back to lazy instantiation.
        effects == null || effects.any { it.type == AudioEffect.EFFECT_TYPE_EQUALIZER }
      } catch (_: RuntimeException) {
        false
      }
    }
  }
}
