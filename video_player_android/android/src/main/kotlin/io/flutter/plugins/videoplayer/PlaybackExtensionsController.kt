// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import androidx.annotation.OptIn
import androidx.media3.common.Player
import androidx.media3.common.text.CueGroup
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer

/**
 * Coordinates equalizer, embedded subtitle, live/DVR window tracking, and runtime playback controls
 * on a single [ExoPlayer] instance via forwarded events from [ExoPlayerEventListener].
 */
@OptIn(UnstableApi::class)
internal class PlaybackExtensionsController(
    private val player: ExoPlayer,
    options: VideoPlayerOptions,
    appContext: Context?,
    isTextureView: Boolean,
    callbacks: VideoPlayerCallbacks,
) {
  lateinit var equalizer: EqualizerController
    private set

  val subtitles = SubtitleController(player, callbacks)
  val liveWindow = LiveWindowController(player, callbacks::onPlaybackWindowChanged)
  val playbackControl: PlaybackControlController

  private var disposed: Boolean = false

  init {
    playbackControl =
        PlaybackControlController(
            player = player,
            options = options,
            appContext = appContext,
            isTextureView = isTextureView,
            callbacks = callbacks,
            onRequiredAudioOffloadToggled = { required ->
              if (::equalizer.isInitialized) {
                equalizer.onRequiredAudioOffloadChanged(required)
              }
            },
        )
    equalizer =
        EqualizerController(
            player = player,
            onStateChanged = callbacks::onEqualizerStateChanged,
            offloadBridge = playbackControl,
        )
  }

  fun attach() {
    val state = player.playbackState
    if (state == Player.STATE_READY || state == Player.STATE_BUFFERING) {
      liveWindow.attach()
      subtitles.attach()
      equalizer.attach()
      playbackControl.attach()
    }
  }

  fun onEvents(player: Player, events: Player.Events) {
    if (disposed) {
      return
    }
    if (events.contains(Player.EVENT_TRACKS_CHANGED)) {
      subtitles.onTracksChanged(player.currentTracks)
      equalizer.onTracksChanged()
      playbackControl.onTracksChanged()
    }
    if (events.contains(Player.EVENT_AUDIO_SESSION_ID)) {
      equalizer.onAudioSessionIdChanged(player.audioSessionId)
    }
    if (events.containsAny(
        Player.EVENT_TIMELINE_CHANGED,
        Player.EVENT_AVAILABLE_COMMANDS_CHANGED,
        Player.EVENT_MEDIA_ITEM_TRANSITION,
        Player.EVENT_POSITION_DISCONTINUITY)) {
      liveWindow.onWindowStatePotentiallyChanged()
    }
    if (events.contains(Player.EVENT_PLAYBACK_STATE_CHANGED) &&
        player.playbackState == Player.STATE_READY) {
      liveWindow.onWindowStatePotentiallyChanged()
      equalizer.onTracksChanged()
      playbackControl.onTracksChanged()
    }
  }

  fun onPositionDiscontinuity(reason: Int) {
    if (!disposed) {
      if (reason == Player.DISCONTINUITY_REASON_SEEK ||
          reason == Player.DISCONTINUITY_REASON_SEEK_ADJUSTMENT ||
          reason == Player.DISCONTINUITY_REASON_REMOVE) {
        subtitles.onPositionDiscontinuity()
      }
    }
  }

  fun onAudioSessionIdChanged(audioSessionId: Int) {
    if (!disposed) {
      equalizer.onAudioSessionIdChanged(audioSessionId)
    }
  }

  fun onCues(cueGroup: CueGroup) {
    if (!disposed) {
      subtitles.onCues(cueGroup)
    }
  }

  fun dispose() {
    disposed = true
    equalizer.dispose()
    subtitles.dispose()
    liveWindow.dispose()
    playbackControl.dispose()
  }
}
