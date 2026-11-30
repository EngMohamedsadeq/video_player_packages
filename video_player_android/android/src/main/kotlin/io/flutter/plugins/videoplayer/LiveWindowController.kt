// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Player
import androidx.media3.common.Timeline
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer

/**
 * Tracks the active [Timeline.Window] on [ExoPlayer] to expose live stream status, DVR window
 * bounds, sliding-window seek translation, and jumping to the live edge.
 */
@OptIn(UnstableApi::class)
internal class LiveWindowController(
    private val player: ExoPlayer,
    private val onWindowChanged: (PlatformPlaybackWindow) -> Unit,
) {
  private val window = Timeline.Window()
  private var firstPeriodUid: Any? = null
  private var periodRevision: Long = 0L
  private var lastPublishedWindow: PlatformPlaybackWindow? = null
  private var disposed: Boolean = false

  fun attach() {
    publishWindow()
  }

  fun onWindowStatePotentiallyChanged() {
    if (!disposed) {
      publishWindow()
    }
  }

  fun getPlaybackWindow(): PlatformPlaybackWindow {
    if (disposed) {
      return buildWindowSnapshot(null)
    }
    return buildWindowSnapshot(currentWindow())
  }

  fun seekInWindow(request: PlaybackWindowSeekRequest) {
    val activeWindow = currentWindow() ?: return
    if (!canSeek(activeWindow)) {
      return
    }
    val targetMs = request.positionMs
    val originStartMs = request.originWindowStartTimeMs
    val originPeriod = request.originPeriodRevision
    val originPeriodStartMs = request.originPositionInFirstPeriodMs

    val translatedMs =
        when {
          originStartMs != null && activeWindow.windowStartTimeMs != C.TIME_UNSET ->
              targetMs + originStartMs - activeWindow.windowStartTimeMs
          originPeriod != null &&
              originPeriod == periodRevision &&
              originPeriodStartMs != null ->
              targetMs + originPeriodStartMs - activeWindow.positionInFirstPeriodMs
          originPeriod != null -> return
          else -> targetMs
        }

    val maxDurationMs = activeWindow.durationMs.takeIf { it >= 0L } ?: Long.MAX_VALUE
    player.seekTo(translatedMs.coerceIn(0L, maxDurationMs))
  }

  fun seekToLivePosition() {
    val activeWindow = currentWindow() ?: return
    if (canSeekToLive(activeWindow)) {
      player.seekToDefaultPosition()
    }
  }

  fun dispose() {
    disposed = true
  }

  private fun currentWindow(): Timeline.Window? {
    val timeline = player.currentTimeline
    if (timeline.isEmpty) {
      return null
    }
    val itemIndex = player.currentMediaItemIndex
    if (itemIndex !in 0 until timeline.windowCount) {
      return null
    }
    val current = timeline.getWindow(itemIndex, window)
    if (current.isPlaceholder) {
      return null
    }
    val periodUid = timeline.getUidOfPeriod(current.firstPeriodIndex)
    if (firstPeriodUid != periodUid) {
      firstPeriodUid = periodUid
      periodRevision++
    }
    return current
  }

  private fun canSeek(activeWindow: Timeline.Window?): Boolean {
    return activeWindow?.isSeekable == true &&
        player.isCommandAvailable(Player.COMMAND_SEEK_IN_CURRENT_MEDIA_ITEM)
  }

  private fun canSeekToLive(activeWindow: Timeline.Window?): Boolean {
    return activeWindow?.isLive == true &&
        activeWindow.isDynamic &&
        player.isCommandAvailable(Player.COMMAND_SEEK_TO_DEFAULT_POSITION)
  }

  private fun buildWindowSnapshot(activeWindow: Timeline.Window?): PlatformPlaybackWindow {
    if (activeWindow == null) {
      return PlatformPlaybackWindow(
          isKnown = false,
          streamType = PlatformStreamType.UNKNOWN,
          isLive = false,
          isDynamic = false,
          isSeekable = false,
          isDvrSupported = false,
          canSeekToLive = false,
      )
    }

    val isLive = activeWindow.isLive
    val isDynamic = activeWindow.isDynamic
    val seekable = canSeek(activeWindow)
    val durationMs = activeWindow.durationMs.takeUnless { it == C.TIME_UNSET }
    val isDvrSupported = isLive && seekable && durationMs != null && durationMs > 0L
    val goLive = canSeekToLive(activeWindow)
    val nativeLiveOffsetMs =
        if (isLive) player.currentLiveOffset.takeUnless { it == C.TIME_UNSET } else null
    val capturedPositionMs =
        if (nativeLiveOffsetMs != null) player.currentPosition.coerceAtLeast(0L) else null
    val streamType =
        when {
          !isLive -> PlatformStreamType.STANDARD
          isDvrSupported -> PlatformStreamType.LIVE_DVR
          else -> PlatformStreamType.LIVE
        }

    return PlatformPlaybackWindow(
        isKnown = true,
        streamType = streamType,
        isLive = isLive,
        isDynamic = isDynamic,
        isSeekable = seekable,
        isDvrSupported = isDvrSupported,
        canSeekToLive = goLive,
        durationMs = durationMs,
        defaultPositionMs = activeWindow.defaultPositionMs.takeUnless { it == C.TIME_UNSET },
        windowStartTimeMs = activeWindow.windowStartTimeMs.takeUnless { it == C.TIME_UNSET },
        periodRevision = periodRevision,
        positionInFirstPeriodMs = activeWindow.positionInFirstPeriodMs,
        nativeLiveOffsetMs = nativeLiveOffsetMs,
        capturedPositionMs = capturedPositionMs,
    )
  }

  private fun publishWindow() {
    if (disposed) {
      return
    }
    val snapshot = buildWindowSnapshot(currentWindow())
    if (snapshot != lastPublishedWindow) {
      lastPublishedWindow = snapshot
      onWindowChanged(snapshot)
    }
  }
}
