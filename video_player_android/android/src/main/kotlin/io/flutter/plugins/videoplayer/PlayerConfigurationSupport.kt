// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Process
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.TrackSelectionParameters
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultLoadControl
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.ScrubbingModeParameters
import androidx.media3.exoplayer.mediacodec.MediaCodecInfo
import androidx.media3.exoplayer.mediacodec.MediaCodecSelector
import androidx.media3.exoplayer.trackselection.DefaultTrackSelector
import androidx.media3.exoplayer.upstream.DefaultBandwidthMeter
import androidx.media3.exoplayer.upstream.DefaultLoadErrorHandlingPolicy
import androidx.media3.exoplayer.upstream.LoadErrorHandlingPolicy
import kotlin.math.max
import kotlin.math.min

/** Filters or reorders [MediaCodecInfo] lists returned by [MediaCodecSelector.DEFAULT]. */
@OptIn(UnstableApi::class)
internal class ModeAwareMediaCodecSelector(
    private val mode: PlatformDecoderMode,
) : MediaCodecSelector {
  override fun getDecoderInfos(
      mimeType: String,
      requiresSecureDecoder: Boolean,
      requiresTunnelingDecoder: Boolean,
  ): List<MediaCodecInfo> {
    val available =
        MediaCodecSelector.DEFAULT.getDecoderInfos(
            mimeType, requiresSecureDecoder, requiresTunnelingDecoder)
    return when (mode) {
      PlatformDecoderMode.AUTO -> available
      PlatformDecoderMode.HARDWARE_ONLY -> available.filter { it.hardwareAccelerated }
      PlatformDecoderMode.SOFTWARE_ONLY -> available.filter { it.softwareOnly }
      PlatformDecoderMode.PREFER_HARDWARE ->
          available.sortedWith(
              compareByDescending<MediaCodecInfo> { it.hardwareAccelerated }
                  .thenBy { it.softwareOnly })
      PlatformDecoderMode.PREFER_SOFTWARE ->
          available.sortedWith(
              compareByDescending<MediaCodecInfo> { it.softwareOnly }
                  .thenBy { it.hardwareAccelerated })
    }
  }
}

/** [DefaultLoadErrorHandlingPolicy] with configurable retry counts and backoff caps. */
@OptIn(UnstableApi::class)
internal class ConfigurableLoadErrorHandlingPolicy(
    minimumRetryCount: Int?,
    private val initialRetryDelayMs: Long?,
    private val maxRetryDelayMs: Long?,
) : DefaultLoadErrorHandlingPolicy(minimumRetryCount ?: -1) {
  init {
    require(minimumRetryCount == null || minimumRetryCount >= 0) {
      "minimumLoadableRetryCount must be at least 0"
    }
    require(initialRetryDelayMs == null || initialRetryDelayMs >= 0L) {
      "initialRetryDelayMs must be at least 0"
    }
    require(maxRetryDelayMs == null || maxRetryDelayMs >= 0L) {
      "maxRetryDelayMs must be at least 0"
    }
    if (initialRetryDelayMs != null && maxRetryDelayMs != null) {
      require(maxRetryDelayMs >= initialRetryDelayMs) {
        "maxRetryDelayMs must be >= initialRetryDelayMs"
      }
    }
  }

  override fun getRetryDelayMsFor(loadErrorInfo: LoadErrorHandlingPolicy.LoadErrorInfo): Long {
    val defaultDelay = super.getRetryDelayMsFor(loadErrorInfo)
    if (defaultDelay == C.TIME_UNSET) {
      return C.TIME_UNSET
    }
    if (initialRetryDelayMs == null && maxRetryDelayMs == null) {
      return defaultDelay
    }
    val base = initialRetryDelayMs
    val cap = maxRetryDelayMs
    if (base == null) {
      return min(defaultDelay, cap!!)
    }
    val effectiveCap = cap ?: max(5000L, base)
    val shift = min(max(0, loadErrorInfo.errorCount - 1), 10)
    var delay = min(base, effectiveCap)
    repeat(shift) {
      delay =
          if (delay >= effectiveCap) {
            effectiveCap
          } else {
            min(effectiveCap, delay * 2L)
          }
    }
    return delay
  }
}

/** Shared Media3 configuration, validation, and track-parameter builders. */
@OptIn(UnstableApi::class)
internal object PlayerConfigurationSupport {

  fun configureExoPlayerBuilder(
      context: Context,
      builder: ExoPlayer.Builder,
      options: VideoPlayerOptions,
      asset: VideoAsset,
      isTextureView: Boolean,
  ) {
    val loadControl = buildLoadControl(options)
    if (loadControl != null) {
      builder.setLoadControl(loadControl)
    }

    val renderersFactory = buildRenderersFactory(context, options.decoderOptions)
    if (renderersFactory != null) {
      builder.setRenderersFactory(renderersFactory)
    }

    val initialBitrate = options.networkOptions?.initialBitrateEstimate
    if (initialBitrate != null) {
      require(initialBitrate > 0L) { "initialBitrateEstimate must be greater than 0" }
      val bandwidthMeter =
          DefaultBandwidthMeter.Builder(context).setInitialBitrateEstimate(initialBitrate).build()
      builder.setBandwidthMeter(bandwidthMeter)
    }

    val trackSelector = DefaultTrackSelector(context)
    val offloadPrefs = options.audioOffloadPreferences
    val constraints = options.qualityConstraints
    if (offloadPrefs != null || constraints != null) {
      val paramBuilder = trackSelector.buildUponParameters()
      if (offloadPrefs != null) {
        paramBuilder.setAudioOffloadPreferences(toMedia3AudioOffloadPreferences(offloadPrefs))
      }
      if (constraints != null) {
        applyQualityConstraintsToBuilder(paramBuilder, constraints, clearOverrides = false)
      }
      trackSelector.setParameters(paramBuilder.build())
    }

    builder.setTrackSelector(trackSelector).setMediaSourceFactory(asset.getMediaSourceFactory(context))

    val wakeMode = options.wakeMode
    if (wakeMode != null && wakeMode != PlatformWakeMode.NONE && hasWakeLockPermission(context)) {
      builder.setWakeMode(toMedia3WakeMode(wakeMode))
    }

    val handleNoisy = options.handleAudioBecomingNoisy
    if (handleNoisy != null && handleNoisy) {
      builder.setHandleAudioBecomingNoisy(true)
    }

    val scrubbing = options.scrubbingParameters
    if (scrubbing != null) {
      builder.setScrubbingModeParameters(toMedia3ScrubbingParameters(scrubbing))
    }

    val frameRateStrategy = options.videoFrameRateStrategy
    if (frameRateStrategy != null &&
        frameRateStrategy != PlatformVideoFrameRateStrategy.OFF &&
        supportsVideoChangeFrameRateStrategy(isTextureView)) {
      builder.setVideoChangeFrameRateStrategy(toMedia3FrameRateStrategy(frameRateStrategy))
    }
  }

  fun buildRenderersFactory(
      context: Context,
      decoderOptions: PlatformDecoderOptions?,
  ): DefaultRenderersFactory? {
    if (decoderOptions == null) {
      return null
    }
    if (decoderOptions.decoderMode == PlatformDecoderMode.AUTO &&
        !decoderOptions.enableDecoderFallback) {
      return null
    }
    val factory = DefaultRenderersFactory(context)
    if (decoderOptions.decoderMode != PlatformDecoderMode.AUTO) {
      factory.setMediaCodecSelector(ModeAwareMediaCodecSelector(decoderOptions.decoderMode))
    }
    if (decoderOptions.enableDecoderFallback) {
      factory.setEnableDecoderFallback(true)
    }
    return factory
  }

  fun buildLoadControl(options: VideoPlayerOptions): DefaultLoadControl? {
    val bufferOptions = options.bufferOptions
    val effectiveBackBufferMs = bufferOptions?.backBufferDurationMs ?: options.backBufferDurationMs
    if (effectiveBackBufferMs != null) {
      require(effectiveBackBufferMs >= 0L) { "backBufferDurationMs must be at least 0" }
    }
    val hasExplicitBufferOptions = bufferOptions != null
    val hasPositiveBackBuffer = effectiveBackBufferMs != null && effectiveBackBufferMs > 0L
    if (!hasExplicitBufferOptions && !hasPositiveBackBuffer) {
      return null
    }

    val loadControlBuilder = DefaultLoadControl.Builder()
    if (bufferOptions != null) {
      bufferOptions.streamingBuffer?.let { streaming ->
        val (minMs, maxMs, playMs, rebufferMs) = validateBufferDurations(streaming, "streamingBuffer")
        loadControlBuilder.setBufferDurationsMsForStreaming(minMs, maxMs, playMs, rebufferMs)
      }
      bufferOptions.localBuffer?.let { local ->
        val (minMs, maxMs, playMs, rebufferMs) = validateBufferDurations(local, "localBuffer")
        loadControlBuilder.setBufferDurationsMsForLocalPlayback(minMs, maxMs, playMs, rebufferMs)
      }
      bufferOptions.targetBufferBytes?.let { targetBytes ->
        require(targetBytes > 0L && targetBytes <= Int.MAX_VALUE.toLong()) {
          "targetBufferBytes must be between 1 and Int.MAX_VALUE"
        }
        loadControlBuilder.setTargetBufferBytes(targetBytes.toInt())
      }
      bufferOptions.prioritizeTimeOverSizeThresholdsForStreaming?.let { prioritize ->
        loadControlBuilder.setPrioritizeTimeOverSizeThresholdsForStreaming(prioritize)
      }
      bufferOptions.prioritizeTimeOverSizeThresholdsForLocalPlayback?.let { prioritize ->
        loadControlBuilder.setPrioritizeTimeOverSizeThresholdsForLocalPlayback(prioritize)
      }
    }

    if (hasPositiveBackBuffer) {
      val backBufferInt = min(effectiveBackBufferMs!!, Int.MAX_VALUE.toLong()).toInt()
      val retainFromKeyframe = bufferOptions?.retainBackBufferFromKeyframe ?: true
      loadControlBuilder.setBackBuffer(backBufferInt, retainFromKeyframe)
    } else if (bufferOptions?.retainBackBufferFromKeyframe != null) {
      loadControlBuilder.setBackBuffer(0, bufferOptions.retainBackBufferFromKeyframe)
    }

    return loadControlBuilder.build()
  }

  private data class ValidatedDurations(
      val minMs: Int,
      val maxMs: Int,
      val playMs: Int,
      val rebufferMs: Int,
  )

  private fun validateBufferDurations(
      durations: PlatformBufferDurations,
      scope: String,
  ): ValidatedDurations {
    val minMs = clampToInt(durations.minBufferMs, "$scope.minBufferMs")
    val maxMs = clampToInt(durations.maxBufferMs, "$scope.maxBufferMs")
    val playMs = clampToInt(durations.bufferForPlaybackMs, "$scope.bufferForPlaybackMs")
    val rebufferMs =
        clampToInt(
            durations.bufferForPlaybackAfterRebufferMs, "$scope.bufferForPlaybackAfterRebufferMs")
    require(playMs >= 0) { "$scope.bufferForPlaybackMs must be >= 0" }
    require(rebufferMs >= 0) { "$scope.bufferForPlaybackAfterRebufferMs must be >= 0" }
    require(minMs >= playMs) { "$scope.minBufferMs must be >= bufferForPlaybackMs" }
    require(minMs >= rebufferMs) {
      "$scope.minBufferMs must be >= bufferForPlaybackAfterRebufferMs"
    }
    require(maxMs >= minMs) { "$scope.maxBufferMs must be >= minBufferMs" }
    return ValidatedDurations(minMs, maxMs, playMs, rebufferMs)
  }

  fun buildLoadErrorHandlingPolicy(
      networkOptions: PlatformNetworkOptions?
  ): DefaultLoadErrorHandlingPolicy? {
    if (networkOptions == null) {
      return null
    }
    val hasRetryConfig =
        networkOptions.minimumLoadableRetryCount != null ||
            networkOptions.initialRetryDelayMs != null ||
            networkOptions.maxRetryDelayMs != null
    if (!hasRetryConfig) {
      return null
    }
    val retryCount =
        networkOptions.minimumLoadableRetryCount?.let {
          require(it >= 0L && it <= Int.MAX_VALUE.toLong()) {
            "minimumLoadableRetryCount must be within 0..Int.MAX_VALUE"
          }
          it.toInt()
        }
    return ConfigurableLoadErrorHandlingPolicy(
        retryCount, networkOptions.initialRetryDelayMs, networkOptions.maxRetryDelayMs)
  }

  fun toMedia3WakeMode(mode: PlatformWakeMode): Int {
    return when (mode) {
      PlatformWakeMode.NONE -> C.WAKE_MODE_NONE
      PlatformWakeMode.LOCAL -> C.WAKE_MODE_LOCAL
      PlatformWakeMode.NETWORK -> C.WAKE_MODE_NETWORK
    }
  }

  fun toMedia3AudioOffloadPreferences(
      prefs: PlatformAudioOffloadPreferences
  ): TrackSelectionParameters.AudioOffloadPreferences {
    val modeInt =
        when (prefs.mode) {
          PlatformAudioOffloadMode.DISABLED ->
              TrackSelectionParameters.AudioOffloadPreferences.AUDIO_OFFLOAD_MODE_DISABLED
          PlatformAudioOffloadMode.ENABLED ->
              TrackSelectionParameters.AudioOffloadPreferences.AUDIO_OFFLOAD_MODE_ENABLED
          PlatformAudioOffloadMode.REQUIRED ->
              TrackSelectionParameters.AudioOffloadPreferences.AUDIO_OFFLOAD_MODE_REQUIRED
        }
    return TrackSelectionParameters.AudioOffloadPreferences.Builder()
        .setAudioOffloadMode(modeInt)
        .setIsGaplessSupportRequired(prefs.isGaplessSupportRequired)
        .setIsSpeedChangeSupportRequired(prefs.isSpeedChangeSupportRequired)
        .build()
  }

  fun toMedia3ScrubbingParameters(params: PlatformScrubbingModeParameters): ScrubbingModeParameters {
    val before = params.fractionalSeekToleranceBefore
    val after = params.fractionalSeekToleranceAfter
    require((before == null) == (after == null)) {
      "fractionalSeekToleranceBefore and fractionalSeekToleranceAfter must both be set or both null"
    }
    if (before != null && after != null) {
      require(!before.isNaN() && before in 0.0..1.0) {
        "fractionalSeekToleranceBefore must be within [0.0, 1.0]"
      }
      require(!after.isNaN() && after in 0.0..1.0) {
        "fractionalSeekToleranceAfter must be within [0.0, 1.0]"
      }
    }
    val disabledTypes = mutableSetOf<Int>()
    if (params.disableAudioTrack) {
      disabledTypes.add(C.TRACK_TYPE_AUDIO)
    }
    if (params.disableMetadataTrack) {
      disabledTypes.add(C.TRACK_TYPE_METADATA)
    }
    return ScrubbingModeParameters.Builder()
        .setDisabledTrackTypes(disabledTypes)
        .setFractionalSeekTolerance(before, after)
        .setShouldIncreaseCodecOperatingRate(params.shouldIncreaseCodecOperatingRate)
        .setAllowSkippingMediaCodecFlush(params.allowSkippingMediaCodecFlush)
        .setAllowSkippingKeyFrameReset(params.allowSkippingKeyFrameReset)
        .setShouldEnableDynamicScheduling(params.shouldEnableDynamicScheduling)
        .setUseDecodeOnlyFlag(params.useDecodeOnlyFlag)
        .build()
  }

  fun toMedia3FrameRateStrategy(strategy: PlatformVideoFrameRateStrategy): Int {
    return when (strategy) {
      PlatformVideoFrameRateStrategy.OFF -> C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_OFF
      PlatformVideoFrameRateStrategy.ONLY_IF_SEAMLESS ->
          C.VIDEO_CHANGE_FRAME_RATE_STRATEGY_ONLY_IF_SEAMLESS
    }
  }

  fun updateTrackSelectionParameters(
      player: ExoPlayer,
      transform: (TrackSelectionParameters.Builder) -> Unit,
  ) {
    val selector = player.trackSelector as? DefaultTrackSelector
    if (selector != null) {
      val builder = selector.buildUponParameters()
      transform(builder)
      selector.setParameters(builder.build())
    } else {
      val builder = player.trackSelectionParameters.buildUpon()
      transform(builder)
      player.trackSelectionParameters = builder.build()
    }
  }

  fun applyQualityConstraintsToBuilder(
      builder: TrackSelectionParameters.Builder,
      constraints: PlatformQualityConstraints,
      clearOverrides: Boolean = true,
  ) {
    val maxW = constraints.maxWidth?.let { clampPositiveInt(it, "maxWidth") } ?: Int.MAX_VALUE
    val maxH = constraints.maxHeight?.let { clampPositiveInt(it, "maxHeight") } ?: Int.MAX_VALUE
    val minW = constraints.minWidth?.let { clampNonNegativeInt(it, "minWidth") } ?: 0
    val minH = constraints.minHeight?.let { clampNonNegativeInt(it, "minHeight") } ?: 0
    require(minW <= maxW) { "minWidth ($minW) must be <= maxWidth ($maxW)" }
    require(minH <= maxH) { "minHeight ($minH) must be <= maxHeight ($maxH)" }

    val maxFps =
        constraints.maxFrameRate?.let { clampPositiveInt(it, "maxFrameRate") } ?: Int.MAX_VALUE
    val minFps = constraints.minFrameRate?.let { clampNonNegativeInt(it, "minFrameRate") } ?: 0
    require(minFps <= maxFps) { "minFrameRate ($minFps) must be <= maxFrameRate ($maxFps)" }

    val maxVBitrate =
        constraints.maxVideoBitrate?.let { clampPositiveInt(it, "maxVideoBitrate") }
            ?: Int.MAX_VALUE
    val minVBitrate =
        constraints.minVideoBitrate?.let { clampNonNegativeInt(it, "minVideoBitrate") } ?: 0
    require(minVBitrate <= maxVBitrate) {
      "minVideoBitrate ($minVBitrate) must be <= maxVideoBitrate ($maxVBitrate)"
    }

    val maxABitrate =
        constraints.maxAudioBitrate?.let { clampPositiveInt(it, "maxAudioBitrate") }
            ?: Int.MAX_VALUE
    val maxAChannels =
        constraints.maxAudioChannelCount?.let { clampPositiveInt(it, "maxAudioChannelCount") }
            ?: Int.MAX_VALUE
    require(!(constraints.forceLowestBitrate && constraints.forceHighestSupportedBitrate)) {
      "forceLowestBitrate and forceHighestSupportedBitrate cannot both be true"
    }

    builder
        .setMaxVideoSize(maxW, maxH)
        .setMinVideoSize(minW, minH)
        .setMaxVideoFrameRate(maxFps)
        .setMinVideoFrameRate(minFps)
        .setMaxVideoBitrate(maxVBitrate)
        .setMinVideoBitrate(minVBitrate)
        .setMaxAudioBitrate(maxABitrate)
        .setMaxAudioChannelCount(maxAChannels)
        .setForceLowestBitrate(constraints.forceLowestBitrate)
        .setForceHighestSupportedBitrate(constraints.forceHighestSupportedBitrate)

    if (constraints.preferredVideoMimeTypes.isEmpty()) {
      builder.setPreferredVideoMimeTypes()
    } else {
      builder.setPreferredVideoMimeTypes(*constraints.preferredVideoMimeTypes.toTypedArray())
    }
    if (constraints.preferredAudioMimeTypes.isEmpty()) {
      builder.setPreferredAudioMimeTypes()
    } else {
      builder.setPreferredAudioMimeTypes(*constraints.preferredAudioMimeTypes.toTypedArray())
    }
    if (builder is DefaultTrackSelector.Parameters.Builder) {
      builder.setExceedVideoConstraintsIfNecessary(constraints.exceedVideoConstraintsIfNecessary)
    }

    if (clearOverrides) {
      val hasVideoConstraint =
          constraints.maxWidth != null ||
              constraints.maxHeight != null ||
              constraints.minWidth != null ||
              constraints.minHeight != null ||
              constraints.maxFrameRate != null ||
              constraints.minFrameRate != null ||
              constraints.maxVideoBitrate != null ||
              constraints.minVideoBitrate != null ||
              constraints.forceLowestBitrate ||
              constraints.forceHighestSupportedBitrate ||
              constraints.preferredVideoMimeTypes.isNotEmpty()
      val hasAudioConstraint =
          constraints.maxAudioBitrate != null ||
              constraints.maxAudioChannelCount != null ||
              constraints.forceLowestBitrate ||
              constraints.forceHighestSupportedBitrate ||
              constraints.preferredAudioMimeTypes.isNotEmpty()
      if (hasVideoConstraint) {
        builder.clearOverridesOfType(C.TRACK_TYPE_VIDEO)
      }
      if (hasAudioConstraint) {
        builder.clearOverridesOfType(C.TRACK_TYPE_AUDIO)
      }
    }
  }

  fun clearQualityConstraintsOnBuilder(builder: TrackSelectionParameters.Builder) {
    builder
        .clearVideoSizeConstraints()
        .setMaxVideoFrameRate(Int.MAX_VALUE)
        .setMinVideoFrameRate(0)
        .setMaxVideoBitrate(Int.MAX_VALUE)
        .setMinVideoBitrate(0)
        .setMaxAudioBitrate(Int.MAX_VALUE)
        .setMaxAudioChannelCount(Int.MAX_VALUE)
        .setForceLowestBitrate(false)
        .setForceHighestSupportedBitrate(false)
        .setPreferredVideoMimeTypes()
        .setPreferredAudioMimeTypes()
    if (builder is DefaultTrackSelector.Parameters.Builder) {
      builder.setExceedVideoConstraintsIfNecessary(true)
    }
  }

  fun hasWakeLockPermission(context: Context): Boolean {
    return try {
      context.checkPermission(Manifest.permission.WAKE_LOCK, Process.myPid(), Process.myUid()) ==
          PackageManager.PERMISSION_GRANTED
    } catch (_: Throwable) {
      false
    }
  }

  fun supportsVideoChangeFrameRateStrategy(isTextureView: Boolean): Boolean {
    return !isTextureView && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R
  }

  private fun clampPositiveInt(value: Long, name: String): Int {
    require(value > 0L) { "$name must be > 0" }
    return min(value, Int.MAX_VALUE.toLong()).toInt()
  }

  private fun clampNonNegativeInt(value: Long, name: String): Int {
    require(value >= 0L) { "$name must be >= 0" }
    return min(value, Int.MAX_VALUE.toLong()).toInt()
  }

  private fun clampToInt(value: Long, name: String): Int {
    require(value in Int.MIN_VALUE.toLong()..Int.MAX_VALUE.toLong()) {
      "$name exceeds Int range"
    }
    return value.toInt()
  }
}
