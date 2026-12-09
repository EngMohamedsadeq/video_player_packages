// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import androidx.annotation.OptIn
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.effect.Presentation
import androidx.media3.exoplayer.SeekParameters
import androidx.media3.inspector.FrameExtractor
import com.google.common.util.concurrent.ListenableFuture
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors
import kotlin.math.min
import kotlin.math.roundToInt

/** Extracts preview frames independently of the playback decoder. */
@OptIn(UnstableApi::class)
internal class VideoFrameExtractor(
    private val context: Context,
    private val mediaItem: MediaItem,
) : AutoCloseable {
  private val handler = Handler(Looper.getMainLooper())
  private var decoder: FrameExtractor? = null
  private var decoderHeight = 0
  private var closed = false
  private var pending: Request? = null
  private val idleRelease = Runnable { releaseDecoder() }

  private class Request(val callback: (ByteArray?) -> Unit) {
    var future: ListenableFuture<FrameExtractor.Frame>? = null
    var timeout: Runnable? = null
  }

  fun getFrameAt(
      positionMs: Long,
      maxWidth: Int,
      maxHeight: Int,
      quality: Int,
      videoWidth: Int,
      videoHeight: Int,
      pixelRatio: Float,
      callback: (ByteArray?) -> Unit,
  ) {
    if (closed || pending != null || videoWidth <= 0 || videoHeight <= 0) {
      callback(null)
      return
    }
    handler.removeCallbacks(idleRelease)
    val ratio = pixelRatio.takeIf { it.isFinite() && it > 0 } ?: 1f
    val displayWidth = videoWidth * ratio.toDouble()
    val scale = min(1.0, min(maxWidth / displayWidth, maxHeight.toDouble() / videoHeight))
    val height = (videoHeight * scale).roundToInt().coerceAtLeast(1)
    val request = Request(callback)
    pending = request
    try {
      if (decoder == null || decoderHeight != height) {
        releaseDecoder()
        decoder = FrameExtractor.Builder(context, mediaItem)
            .setSeekParameters(SeekParameters.CLOSEST_SYNC)
            .setEffects(listOf(Presentation.createForHeight(height)))
            .build()
        decoderHeight = height
      }
      val future = checkNotNull(decoder).getFrame(positionMs)
      request.future = future
      val timeout = Runnable {
        if (pending === request) {
          future.cancel(true)
          releaseDecoder()
          finish(request, null)
        }
      }
      request.timeout = timeout
      handler.postDelayed(timeout, 8000L)
      future.addListener({
        val bytes = try {
          encode(future.get().bitmap, maxWidth, maxHeight, quality)
        } catch (_: Exception) {
          null
        }
        handler.post { finish(request, bytes) }
      }, encodingExecutor)
    } catch (_: Exception) {
      request.future?.cancel(true)
      releaseDecoder()
      finish(request, null)
    }
  }

  private fun finish(request: Request, bytes: ByteArray?) {
    if (pending !== request) return
    request.timeout?.let { handler.removeCallbacks(it) }
    pending = null
    if (!closed) handler.postDelayed(idleRelease, 2000L)
    request.callback(if (closed) null else bytes)
  }

  private fun releaseDecoder() {
    val previous = decoder
    decoder = null
    decoderHeight = 0
    try {
      previous?.close()
    } catch (_: RuntimeException) {
      // Preview cleanup must not interrupt playback cleanup.
    }
  }

  override fun close() {
    if (closed) return
    closed = true
    handler.removeCallbacks(idleRelease)
    pending?.let {
      it.future?.cancel(true)
      finish(it, null)
    }
    releaseDecoder()
  }

  private companion object {
    val encodingExecutor = Executors.newSingleThreadExecutor { task ->
      Thread(task, "VideoFrameEncoding").apply { isDaemon = true }
    }

    fun encode(bitmap: Bitmap, maxWidth: Int, maxHeight: Int, quality: Int): ByteArray? {
      val scale = min(1.0, min(maxWidth.toDouble() / bitmap.width,
          maxHeight.toDouble() / bitmap.height))
      val image = if (scale < 1.0) {
        Bitmap.createScaledBitmap(bitmap, (bitmap.width * scale).roundToInt().coerceAtLeast(1),
            (bitmap.height * scale).roundToInt().coerceAtLeast(1), true)
      } else bitmap
      return try {
        ByteArrayOutputStream().use {
          if (image.compress(Bitmap.CompressFormat.JPEG, quality, it)) it.toByteArray() else null
        }
      } finally {
        if (image !== bitmap) image.recycle()
      }
    }
  }
}
