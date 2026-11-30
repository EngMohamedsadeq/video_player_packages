// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

internal class VideoPlayerOptions(
    @JvmField var mixWithOthers: Boolean = false,
    /**
     * The duration of the back buffer in milliseconds, used to configure ExoPlayer's load control.
     */
    @JvmField var backBufferDurationMs: Long? = null,
    @JvmField var decoderOptions: PlatformDecoderOptions? = null,
    @JvmField var bufferOptions: PlatformBufferOptions? = null,
    @JvmField var networkOptions: PlatformNetworkOptions? = null,
    @JvmField var audioOffloadPreferences: PlatformAudioOffloadPreferences? = null,
    @JvmField var wakeMode: PlatformWakeMode? = null,
    @JvmField var handleAudioBecomingNoisy: Boolean? = null,
    @JvmField var scrubbingParameters: PlatformScrubbingModeParameters? = null,
    @JvmField var videoFrameRateStrategy: PlatformVideoFrameRateStrategy? = null,
    @JvmField var qualityConstraints: PlatformQualityConstraints? = null,
) {

  /** Copy constructor to ensure all options are reliably copied. */
  constructor(
      other: VideoPlayerOptions
  ) : this(
      mixWithOthers = other.mixWithOthers,
      backBufferDurationMs = other.backBufferDurationMs,
      decoderOptions = other.decoderOptions,
      bufferOptions = other.bufferOptions,
      networkOptions = other.networkOptions,
      audioOffloadPreferences = other.audioOffloadPreferences,
      wakeMode = other.wakeMode,
      handleAudioBecomingNoisy = other.handleAudioBecomingNoisy,
      scrubbingParameters = other.scrubbingParameters,
      videoFrameRateStrategy = other.videoFrameRateStrategy,
      qualityConstraints = other.qualityConstraints,
  )
}
