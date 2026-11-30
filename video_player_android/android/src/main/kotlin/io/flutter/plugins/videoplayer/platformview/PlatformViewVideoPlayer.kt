// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer.platformview

import android.content.Context
import androidx.annotation.OptIn
import androidx.annotation.VisibleForTesting
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugins.videoplayer.ExoPlayerEventListener
import io.flutter.plugins.videoplayer.PlayerConfigurationSupport
import io.flutter.plugins.videoplayer.VideoAsset
import io.flutter.plugins.videoplayer.VideoPlayer
import io.flutter.plugins.videoplayer.VideoPlayerCallbacks
import io.flutter.plugins.videoplayer.VideoPlayerOptions
import io.flutter.view.TextureRegistry.SurfaceProducer

/**
 * A subclass of [VideoPlayer] that adds functionality related to platform view as a way of
 * displaying the video in the app.
 */
internal class PlatformViewVideoPlayer // TODO: Migrate to stable API, see
// https://github.com/flutter/flutter/issues/147039.
@OptIn(UnstableApi::class)
@VisibleForTesting
@JvmOverloads
constructor(
    events: VideoPlayerCallbacks,
    mediaItem: MediaItem,
    options: VideoPlayerOptions,
    exoPlayerProvider: () -> ExoPlayer,
    appContext: Context? = null,
) :
    VideoPlayer(
        events, mediaItem, options, /* surfaceProducer */ null, exoPlayerProvider, appContext) {
  override fun createExoPlayerEventListener(
      exoPlayer: ExoPlayer,
      surfaceProducer: SurfaceProducer?
  ): ExoPlayerEventListener {
    return PlatformViewExoPlayerEventListener(exoPlayer, videoPlayerEvents)
  }

  companion object {
    /**
     * Creates a platform view video player.
     *
     * @param context application context.
     * @param events event callbacks.
     * @param asset asset to play.
     * @param options options for playback.
     * @return a video player instance.
     */
    // TODO: Migrate to stable API, see https://github.com/flutter/flutter/issues/147039.
    @OptIn(UnstableApi::class)
    fun create(
        context: Context,
        events: VideoPlayerCallbacks,
        asset: VideoAsset,
        options: VideoPlayerOptions
    ): PlatformViewVideoPlayer {
      val resolvedContext = context.applicationContext ?: context
      return PlatformViewVideoPlayer(
          events,
          asset.mediaItem,
          options,
          exoPlayerProvider = {
            val builder = ExoPlayer.Builder(context)
            PlayerConfigurationSupport.configureExoPlayerBuilder(
                context, builder, options, asset, isTextureView = false)
            builder.build()
          },
          appContext = resolvedContext,
      )
    }
  }
}
