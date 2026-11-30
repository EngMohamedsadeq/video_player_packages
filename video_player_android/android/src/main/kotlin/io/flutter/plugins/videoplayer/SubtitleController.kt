// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.graphics.Bitmap
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.text.Layout
import android.text.Spanned
import android.text.style.AbsoluteSizeSpan
import android.text.style.BackgroundColorSpan
import android.text.style.ForegroundColorSpan
import android.text.style.RelativeSizeSpan
import android.text.style.StrikethroughSpan
import android.text.style.StyleSpan
import android.text.style.SubscriptSpan
import android.text.style.SuperscriptSpan
import android.text.style.TypefaceSpan
import android.text.style.UnderlineSpan
import androidx.annotation.OptIn
import androidx.media3.common.C
import androidx.media3.common.Format
import androidx.media3.common.MimeTypes
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.text.Cue
import androidx.media3.common.text.CueGroup
import androidx.media3.common.text.HorizontalTextInVerticalContextSpan
import androidx.media3.common.text.RubySpan
import androidx.media3.common.text.TextAnnotation
import androidx.media3.common.text.TextEmphasisSpan
import androidx.media3.common.text.VoiceSpan
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Discovers embedded subtitle tracks, handles track selection and disabling, and translates
 * synchronized Media3 [CueGroup] updates (including text spans and off-thread PNG bitmap encoding)
 * to Pigeon DTOs.
 */
@OptIn(UnstableApi::class)
internal class SubtitleController(
    private val player: ExoPlayer,
    private val callbacks: VideoPlayerCallbacks,
) {
  private data class PendingCueSnapshot(
      val baseCue: PlatformSubtitleCue,
      val bitmapCopy: Bitmap?,
      val bitmapWidth: Long?,
      val bitmapHeightPx: Long?,
  )

  private val mainHandler = Handler(Looper.getMainLooper())
  private val bitmapExecutor =
      Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "video_player_subtitle_encoder").apply { isDaemon = true }
      }

  private var lastPublishedTracks: List<ExoPlayerSubtitleTrackData>? = null
  private var lastRawCues: List<Cue>? = null
  private var lastPublishedCues: List<PlatformSubtitleCue> = emptyList()
  private var cueGeneration: Long = 0L
  private var disposed: Boolean = false

  fun attach() {
    publishTracks(player.currentTracks)
    onCues(player.currentCues)
  }

  fun onPositionDiscontinuity() {
    if (!disposed) {
      // Cancel any in-flight bitmap encoding from prior timeline positions.
      cueGeneration++
    }
  }

  fun onTracksChanged(tracks: Tracks) {
    if (disposed) {
      return
    }
    publishTracks(tracks)
    val selectedTrackId = findSelectedSubtitleTrackId(tracks)
    callbacks.onSubtitleTrackChanged(selectedTrackId)
    if (!tracks.isTypeSelected(C.TRACK_TYPE_TEXT) || isTextDisabled()) {
      cueGeneration++
      lastRawCues = emptyList()
      publishCues(emptyList())
    }
  }

  fun onCues(cueGroup: CueGroup) {
    if (disposed) {
      return
    }
    if (isTextDisabled()) {
      cueGeneration++
      lastRawCues = emptyList()
      publishCues(emptyList())
      return
    }
    val rawCues = cueGroup.cues
    if (rawCues == lastRawCues) {
      return
    }

    val generation = ++cueGeneration
    val hasBitmapCue =
        rawCues.any { cue ->
          val bmp = cue.bitmap
          bmp != null && !bmp.isRecycled && bmp.width > 0 && bmp.height > 0
        }

    if (!hasBitmapCue) {
      lastRawCues = rawCues
      val mapped = rawCues.map { mapCue(it, bitmapBytes = null, bitmapWidth = null, bitmapHeightPx = null) }
      publishCues(mapped)
      return
    }

    // Snapshot metadata and copy Cue bitmaps synchronously on the caller thread so ExoPlayer
    // cannot mutate or recycle them while background PNG compression runs.
    val snapshots =
        rawCues.map { cue ->
          val baseCue = mapCue(cue, bitmapBytes = null, bitmapWidth = null, bitmapHeightPx = null)
          val bitmap = cue.bitmap
          if (bitmap != null && !bitmap.isRecycled && bitmap.width > 0 && bitmap.height > 0) {
            val width = bitmap.width.toLong()
            val height = bitmap.height.toLong()
            val copy =
                try {
                  bitmap.copy(bitmap.config ?: Bitmap.Config.ARGB_8888, false)
                } catch (_: RuntimeException) {
                  null
                }
            PendingCueSnapshot(baseCue, copy, width, height)
          } else {
            PendingCueSnapshot(baseCue, null, null, null)
          }
        }

    if (disposed || bitmapExecutor.isShutdown) {
      snapshots.forEach { it.bitmapCopy?.recycle() }
      return
    }

    bitmapExecutor.execute {
      val compressedCues =
          try {
            snapshots.map { snapshot ->
              val copy = snapshot.bitmapCopy
              var pngBytes: ByteArray? = null
              try {
                if (!disposed && generation == cueGeneration && copy != null && !copy.isRecycled) {
                  val stream = ByteArrayOutputStream()
                  if (copy.compress(Bitmap.CompressFormat.PNG, 100, stream)) {
                    pngBytes = stream.toByteArray()
                  }
                }
              } finally {
                copy?.recycle()
              }
              val c = snapshot.baseCue
              PlatformSubtitleCue(
                  text = c.text,
                  spans = c.spans,
                  bitmapPngBytes = pngBytes,
                  bitmapWidth = if (pngBytes != null) snapshot.bitmapWidth else null,
                  bitmapHeightPx = if (pngBytes != null) snapshot.bitmapHeightPx else null,
                  textAlignment = c.textAlignment,
                  multiRowAlignment = c.multiRowAlignment,
                  line = c.line,
                  lineType = c.lineType,
                  lineAnchor = c.lineAnchor,
                  position = c.position,
                  positionAnchor = c.positionAnchor,
                  size = c.size,
                  bitmapHeight = c.bitmapHeight,
                  windowColor = c.windowColor,
                  textSizeType = c.textSizeType,
                  textSize = c.textSize,
                  verticalType = c.verticalType,
                  shearDegrees = c.shearDegrees,
                  zIndex = c.zIndex,
              )
            }
          } catch (_: RuntimeException) {
            snapshots.forEach { it.bitmapCopy?.recycle() }
            return@execute
          }

      mainHandler.post {
        if (disposed || generation != cueGeneration || isTextDisabled()) {
          return@post
        }
        lastRawCues = rawCues
        publishCues(compressedCues)
      }
    }
  }

  fun getSubtitleTracks(): NativeSubtitleTrackData {
    if (disposed) {
      return NativeSubtitleTrackData(emptyList())
    }
    return NativeSubtitleTrackData(extractTracks(player.currentTracks))
  }

  fun selectSubtitleTrack(groupIndex: Long, trackIndex: Long) {
    if (disposed) {
      return
    }
    val tracks = player.currentTracks

    require(groupIndex >= 0 && groupIndex < tracks.groups.size) {
      ("Cannot select subtitle track: groupIndex $groupIndex is out of bounds " +
          "(available groups: ${tracks.groups.size})")
    }

    val group = tracks.groups[groupIndex.toInt()]
    require(group.type == C.TRACK_TYPE_TEXT) {
      ("Cannot select subtitle track: group at index $groupIndex is not a subtitle track " +
          "(type: ${group.type})")
    }
    require(trackIndex >= 0 && trackIndex < group.length) {
      ("Cannot select subtitle track: trackIndex $trackIndex is out of bounds " +
          "(available tracks in group: ${group.length})")
    }
    require(group.isTrackSupported(trackIndex.toInt())) {
      "Cannot select subtitle track: track $trackIndex in group $groupIndex is not supported"
    }

    val alreadySelected = !isTextDisabled() && group.isTrackSelected(trackIndex.toInt())
    val override = TrackSelectionOverride(group.mediaTrackGroup, trackIndex.toInt())

    cueGeneration++
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      builder.setTrackTypeDisabled(C.TRACK_TYPE_TEXT, false).setOverrideForType(override)
    }

    if (alreadySelected) {
      callbacks.onSubtitleTrackChanged("${groupIndex}_$trackIndex")
      return
    }
    lastRawCues = null
    publishCues(emptyList())
  }

  fun disableSubtitleTracks() {
    if (disposed) {
      return
    }
    cueGeneration++
    PlayerConfigurationSupport.updateTrackSelectionParameters(player) { builder ->
      builder.clearOverridesOfType(C.TRACK_TYPE_TEXT).setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true)
    }
    lastRawCues = emptyList()
    publishCues(emptyList())
    publishTracks(player.currentTracks)
  }

  fun dispose() {
    disposed = true
    cueGeneration++
    mainHandler.removeCallbacksAndMessages(null)
    bitmapExecutor.shutdownNow()
    lastRawCues = null
    lastPublishedTracks = null
    lastPublishedCues = emptyList()
  }

  private fun isTextDisabled(): Boolean {
    return player.trackSelectionParameters.disabledTrackTypes.contains(C.TRACK_TYPE_TEXT)
  }

  private fun publishTracks(tracks: Tracks) {
    val extracted = extractTracks(tracks)
    if (extracted != lastPublishedTracks) {
      lastPublishedTracks = extracted
      callbacks.onSubtitleTracksChanged(extracted)
    }
  }

  private fun publishCues(cues: List<PlatformSubtitleCue>) {
    if (cues != lastPublishedCues) {
      lastPublishedCues = cues
      callbacks.onSubtitleCuesChanged(cues)
    }
  }

  private fun extractTracks(tracks: Tracks): List<ExoPlayerSubtitleTrackData> {
    val disabled = isTextDisabled()
    return buildList {
      tracks.groups.forEachIndexed { groupIndex, group ->
        if (group.type != C.TRACK_TYPE_TEXT) {
          return@forEachIndexed
        }
        for (trackIndex in 0 until group.length) {
          if (!group.isTrackSupported(trackIndex)) {
            continue
          }
          val format = group.getTrackFormat(trackIndex)
          val rawMime = format.sampleMimeType
          val codecs = format.codecs
          val effectiveMime =
              if (rawMime == MimeTypes.APPLICATION_MEDIA3_CUES && !codecs.isNullOrEmpty()) {
                codecs
              } else {
                rawMime
              }
          val isClosedCaption =
              (format.roleFlags and C.ROLE_FLAG_CAPTION) != 0 ||
                  effectiveMime == MimeTypes.APPLICATION_CEA608 ||
                  effectiveMime == MimeTypes.APPLICATION_CEA708 ||
                  effectiveMime == MimeTypes.APPLICATION_MP4CEA608
          add(
              ExoPlayerSubtitleTrackData(
                  groupIndex = groupIndex.toLong(),
                  trackIndex = trackIndex.toLong(),
                  label = format.label,
                  language = format.language,
                  isSelected = !disabled && group.isTrackSelected(trackIndex),
                  mimeType = effectiveMime,
                  codecs = format.codecs,
                  isDefault = (format.selectionFlags and C.SELECTION_FLAG_DEFAULT) != 0,
                  isForced = (format.selectionFlags and C.SELECTION_FLAG_FORCED) != 0,
                  isAutoSelect = (format.selectionFlags and C.SELECTION_FLAG_AUTOSELECT) != 0,
                  isClosedCaption = isClosedCaption,
                  accessibilityChannel =
                      if (format.accessibilityChannel != Format.NO_VALUE) {
                        format.accessibilityChannel.toLong()
                      } else {
                        null
                      },
              ))
        }
      }
    }
  }

  private fun findSelectedSubtitleTrackId(tracks: Tracks): String? {
    if (isTextDisabled()) {
      return null
    }
    for ((groupIndex, group) in tracks.groups.withIndex()) {
      if (group.type == C.TRACK_TYPE_TEXT && group.isSelected) {
        for (trackIndex in 0 until group.length) {
          if (group.isTrackSelected(trackIndex) && group.isTrackSupported(trackIndex)) {
            return "${groupIndex}_$trackIndex"
          }
        }
      }
    }
    return null
  }

  private fun mapCue(
      cue: Cue,
      bitmapBytes: ByteArray?,
      bitmapWidth: Long?,
      bitmapHeightPx: Long?,
  ): PlatformSubtitleCue {
    val rawText = cue.text
    val text = rawText?.toString()
    val spans = if (rawText is Spanned) extractSpans(rawText) else emptyList()

    return PlatformSubtitleCue(
        text = text,
        spans = spans,
        bitmapPngBytes = bitmapBytes,
        bitmapWidth = bitmapWidth,
        bitmapHeightPx = bitmapHeightPx,
        textAlignment = mapAlignment(cue.textAlignment),
        multiRowAlignment = mapAlignment(cue.multiRowAlignment),
        line = cue.line.takeUnless { it == Cue.DIMEN_UNSET }?.toDouble(),
        lineType = mapLineType(cue.lineType),
        lineAnchor = mapAnchorType(cue.lineAnchor),
        position = cue.position.takeUnless { it == Cue.DIMEN_UNSET }?.toDouble(),
        positionAnchor = mapAnchorType(cue.positionAnchor),
        size = cue.size.takeUnless { it == Cue.DIMEN_UNSET }?.toDouble(),
        bitmapHeight = cue.bitmapHeight.takeUnless { it == Cue.DIMEN_UNSET }?.toDouble(),
        windowColor = if (cue.windowColorSet) (cue.windowColor.toLong() and 0xFFFFFFFFL) else null,
        textSizeType = mapTextSizeType(cue.textSizeType),
        textSize = cue.textSize.takeUnless { it == Cue.DIMEN_UNSET }?.toDouble(),
        verticalType = mapVerticalType(cue.verticalType),
        shearDegrees = cue.shearDegrees.toDouble(),
        zIndex = cue.zIndex.toLong(),
    )
  }

  private fun extractSpans(spanned: Spanned): List<PlatformSubtitleSpan> {
    val length = spanned.length
    if (length == 0) {
      return emptyList()
    }
    return buildList {
      for (span in spanned.getSpans(0, length, Any::class.java)) {
        val start = spanned.getSpanStart(span)
        val end = spanned.getSpanEnd(span)
        if (start < 0 || end <= start || end > length) {
          continue
        }
        val mapped =
            when (span) {
              is StyleSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = (span.style and Typeface.BOLD) != 0,
                      isItalic = (span.style and Typeface.ITALIC) != 0,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is UnderlineSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = true,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is StrikethroughSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = true,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is ForegroundColorSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      foregroundColor = span.foregroundColor.toLong() and 0xFFFFFFFFL,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is BackgroundColorSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      backgroundColor = span.backgroundColor.toLong() and 0xFFFFFFFFL,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is RelativeSizeSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      relativeFontSize = span.sizeChange.toDouble(),
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is AbsoluteSizeSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      absoluteFontSize = span.size.toDouble(),
                      isFontSizeDip = span.dip,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is TypefaceSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      fontFamily = span.family,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is SuperscriptSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = true,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                  )
              is SubscriptSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = true,
                      isHorizontalInVerticalContext = false,
                  )
              is RubySpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      rubyText = span.rubyText,
                      rubyPosition = mapAnnotationPosition(span.position),
                      isHorizontalInVerticalContext = false,
                  )
              is TextEmphasisSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      emphasisShape = mapEmphasisShape(span.markShape),
                      emphasisFill = mapEmphasisFill(span.markFill),
                      emphasisPosition = mapAnnotationPosition(span.position),
                      isHorizontalInVerticalContext = false,
                  )
              is HorizontalTextInVerticalContextSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = true,
                  )
              is VoiceSpan ->
                  PlatformSubtitleSpan(
                      start = start.toLong(),
                      end = end.toLong(),
                      isBold = false,
                      isItalic = false,
                      isUnderline = false,
                      isStrikethrough = false,
                      isFontSizeDip = false,
                      isSuperscript = false,
                      isSubscript = false,
                      isHorizontalInVerticalContext = false,
                      voiceName = span.name,
                  )
              else -> null
            }
        if (mapped != null) {
          add(mapped)
        }
      }
    }
  }

  private companion object {
    fun mapAlignment(alignment: Layout.Alignment?): PlatformSubtitleAlignment? {
      return when (alignment) {
        Layout.Alignment.ALIGN_NORMAL -> PlatformSubtitleAlignment.NORMAL
        Layout.Alignment.ALIGN_OPPOSITE -> PlatformSubtitleAlignment.OPPOSITE
        Layout.Alignment.ALIGN_CENTER -> PlatformSubtitleAlignment.CENTER
        null -> null
      }
    }

    fun mapLineType(lineType: Int): PlatformSubtitleLineType? {
      return when (lineType) {
        Cue.LINE_TYPE_FRACTION -> PlatformSubtitleLineType.FRACTION
        Cue.LINE_TYPE_NUMBER -> PlatformSubtitleLineType.NUMBER
        else -> null
      }
    }

    fun mapAnchorType(anchorType: Int): PlatformSubtitleAnchorType? {
      return when (anchorType) {
        Cue.ANCHOR_TYPE_START -> PlatformSubtitleAnchorType.START
        Cue.ANCHOR_TYPE_MIDDLE -> PlatformSubtitleAnchorType.MIDDLE
        Cue.ANCHOR_TYPE_END -> PlatformSubtitleAnchorType.END
        else -> null
      }
    }

    fun mapTextSizeType(sizeType: Int): PlatformSubtitleTextSizeType? {
      return when (sizeType) {
        Cue.TEXT_SIZE_TYPE_FRACTIONAL -> PlatformSubtitleTextSizeType.FRACTIONAL
        Cue.TEXT_SIZE_TYPE_FRACTIONAL_IGNORE_PADDING ->
            PlatformSubtitleTextSizeType.FRACTIONAL_IGNORE_PADDING
        Cue.TEXT_SIZE_TYPE_ABSOLUTE -> PlatformSubtitleTextSizeType.ABSOLUTE
        else -> null
      }
    }

    fun mapVerticalType(verticalType: Int): PlatformSubtitleVerticalType? {
      return when (verticalType) {
        Cue.VERTICAL_TYPE_RL -> PlatformSubtitleVerticalType.RIGHT_TO_LEFT
        Cue.VERTICAL_TYPE_LR -> PlatformSubtitleVerticalType.LEFT_TO_RIGHT
        else -> null
      }
    }

    fun mapAnnotationPosition(position: Int): PlatformSubtitleAnnotationPosition {
      return when (position) {
        TextAnnotation.POSITION_BEFORE -> PlatformSubtitleAnnotationPosition.BEFORE
        TextAnnotation.POSITION_AFTER -> PlatformSubtitleAnnotationPosition.AFTER
        else -> PlatformSubtitleAnnotationPosition.UNKNOWN
      }
    }

    fun mapEmphasisShape(shape: Int): PlatformSubtitleEmphasisShape {
      return when (shape) {
        TextEmphasisSpan.MARK_SHAPE_CIRCLE -> PlatformSubtitleEmphasisShape.CIRCLE
        TextEmphasisSpan.MARK_SHAPE_DOT -> PlatformSubtitleEmphasisShape.DOT
        TextEmphasisSpan.MARK_SHAPE_SESAME -> PlatformSubtitleEmphasisShape.SESAME
        else -> PlatformSubtitleEmphasisShape.NONE
      }
    }

    fun mapEmphasisFill(fill: Int): PlatformSubtitleEmphasisFill {
      return when (fill) {
        TextEmphasisSpan.MARK_FILL_FILLED -> PlatformSubtitleEmphasisFill.FILLED
        TextEmphasisSpan.MARK_FILL_OPEN -> PlatformSubtitleEmphasisFill.OPEN
        else -> PlatformSubtitleEmphasisFill.UNKNOWN
      }
    }
  }
}
