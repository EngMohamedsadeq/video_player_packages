// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Text alignment within a subtitle cue box.
enum VideoSubtitleAlignment {
  /// Aligned to the normal reading start edge (e.g., left for LTR text).
  normal,

  /// Aligned to the opposite reading end edge (e.g., right for LTR text).
  opposite,

  /// Centered horizontally within the cue box.
  center,
}

/// Interpretation unit for [VideoSubtitleCue.line].
enum VideoSubtitleLineType {
  /// Line position is a fraction of the viewport height (`0.0` to `1.0`).
  fraction,

  /// Line position is a line number (negative values count from the bottom).
  number,
}

/// Anchor edge used for positioning a subtitle cue box.
enum VideoSubtitleAnchorType {
  /// Anchored at the top or start edge of the cue box.
  start,

  /// Anchored at the center of the cue box.
  middle,

  /// Anchored at the bottom or end edge of the cue box.
  end,
}

/// Unit type for [VideoSubtitleCue.textSize].
enum VideoSubtitleTextSizeType {
  /// Fraction of the viewport height.
  fractional,

  /// Fraction of the viewport height ignoring video padding.
  fractionalIgnorePadding,

  /// Absolute size in pixels.
  absolute,
}

/// Vertical writing direction for a subtitle cue.
enum VideoSubtitleVerticalType {
  /// Vertical writing progressing from right to left.
  rightToLeft,

  /// Vertical writing progressing from left to right.
  leftToRight,
}

/// Position of a ruby or emphasis annotation relative to its base text.
enum VideoSubtitleAnnotationPosition {
  /// Annotation position is unspecified.
  unknown,

  /// Positioned before the base text (above horizontal text, right of vertical).
  before,

  /// Positioned after the base text (below horizontal text, left of vertical).
  after,
}

/// Shape of a text emphasis mark on a [VideoSubtitleSpan].
enum VideoSubtitleEmphasisShape {
  /// No emphasis mark.
  none,

  /// Circular mark.
  circle,

  /// Small dot mark.
  dot,

  /// Sesame-shaped mark.
  sesame,
}

/// Fill style of a text emphasis mark on a [VideoSubtitleSpan].
enum VideoSubtitleEmphasisFill {
  /// Unspecified fill style.
  unknown,

  /// Filled emphasis mark.
  filled,

  /// Outlined emphasis mark.
  open,
}

/// Describes an embedded subtitle or closed-caption track discovered in media.
@immutable
class VideoSubtitleTrack {
  /// Constructs a [VideoSubtitleTrack].
  const VideoSubtitleTrack({
    required this.id,
    required this.isSelected,
    this.label,
    this.language,
    this.mimeType,
    this.codecs,
    this.isDefault = false,
    this.isForced = false,
    this.isAutoSelect = false,
    this.isClosedCaption = false,
    this.accessibilityChannel,
  });

  /// Unique track identifier used with `selectSubtitleTrack`.
  final String id;

  /// Whether this track is currently selected for decoding and display.
  final bool isSelected;

  /// Human-readable label for the track, if provided by the container/manifest.
  final String? label;

  /// IETF BCP 47 or ISO 639 language tag, if available.
  final String? language;

  /// Effective MIME type of the subtitle stream (e.g., `text/vtt`,
  /// `application/x-subrip`, `text/x-ssa`, `application/pgs`,
  /// `application/dvbsubs`, `application/vobsub`).
  final String? mimeType;

  /// Raw codec string reported by the underlying engine, if available.
  final String? codecs;

  /// Whether the track is flagged as default in the container or manifest.
  final bool isDefault;

  /// Whether the track is flagged as forced in the container or manifest.
  final bool isForced;

  /// Whether the track is flagged as auto-selectable.
  final bool isAutoSelect;

  /// Whether the track represents closed captions (e.g., CEA-608/CEA-708).
  final bool isClosedCaption;

  /// Accessibility caption channel number when applicable (e.g., CEA-608/708).
  final int? accessibilityChannel;

  /// Whether this track uses image/bitmap subtitles rather than text cues.
  bool get isBitmap {
    final String? mime = mimeType?.toLowerCase();
    return mime == 'application/pgs' ||
        mime == 'application/dvbsubs' ||
        mime == 'application/vobsub';
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoSubtitleTrack &&
            runtimeType == other.runtimeType &&
            id == other.id &&
            isSelected == other.isSelected &&
            label == other.label &&
            language == other.language &&
            mimeType == other.mimeType &&
            codecs == other.codecs &&
            isDefault == other.isDefault &&
            isForced == other.isForced &&
            isAutoSelect == other.isAutoSelect &&
            isClosedCaption == other.isClosedCaption &&
            accessibilityChannel == other.accessibilityChannel;
  }

  @override
  int get hashCode => Object.hash(
    id,
    isSelected,
    label,
    language,
    mimeType,
    codecs,
    isDefault,
    isForced,
    isAutoSelect,
    isClosedCaption,
    accessibilityChannel,
  );

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoSubtitleTrack')}('
      'id: $id, '
      'isSelected: $isSelected, '
      'label: $label, '
      'language: $language, '
      'mimeType: $mimeType, '
      'codecs: $codecs, '
      'isDefault: $isDefault, '
      'isForced: $isForced, '
      'isAutoSelect: $isAutoSelect, '
      'isClosedCaption: $isClosedCaption, '
      'accessibilityChannel: $accessibilityChannel)';
}

/// Describes inline text formatting over a `[start, end)` UTF-16 range of
/// [VideoSubtitleCue.text].
@immutable
class VideoSubtitleSpan {
  /// Constructs a [VideoSubtitleSpan].
  const VideoSubtitleSpan({
    required this.start,
    required this.end,
    this.isBold = false,
    this.isItalic = false,
    this.isUnderline = false,
    this.isStrikethrough = false,
    this.foregroundColor,
    this.backgroundColor,
    this.relativeFontSize,
    this.absoluteFontSize,
    this.isFontSizeDip = false,
    this.fontFamily,
    this.isSuperscript = false,
    this.isSubscript = false,
    this.rubyText,
    this.rubyPosition,
    this.emphasisShape,
    this.emphasisFill,
    this.emphasisPosition,
    this.isHorizontalInVerticalContext = false,
    this.voiceName,
  });

  /// Inclusive start index in UTF-16 code units within [VideoSubtitleCue.text].
  final int start;

  /// Exclusive end index in UTF-16 code units within [VideoSubtitleCue.text].
  final int end;

  /// Whether bold font weight is applied.
  final bool isBold;

  /// Whether italic font style is applied.
  final bool isItalic;

  /// Whether an underline decoration is applied.
  final bool isUnderline;

  /// Whether a strikethrough decoration is applied.
  final bool isStrikethrough;

  /// Text color as an unsigned 32-bit ARGB integer (`0xAARRGGBB`), if set.
  final int? foregroundColor;

  /// Text highlight background color as an unsigned 32-bit ARGB integer, if set.
  final int? backgroundColor;

  /// Relative font size scale multiplier, if set.
  final double? relativeFontSize;

  /// Absolute font size in pixels or DIPs (see [isFontSizeDip]), if set.
  final double? absoluteFontSize;

  /// Whether [absoluteFontSize] is expressed in density-independent pixels.
  final bool isFontSizeDip;

  /// Font family name, if specified by the subtitle cue.
  final String? fontFamily;

  /// Whether the span is formatted as superscript.
  final bool isSuperscript;

  /// Whether the span is formatted as subscript.
  final bool isSubscript;

  /// Ruby annotation text associated with this range, if present.
  final String? rubyText;

  /// Placement of [rubyText] relative to the annotated text.
  final VideoSubtitleAnnotationPosition? rubyPosition;

  /// Shape of the text emphasis mark, if present.
  final VideoSubtitleEmphasisShape? emphasisShape;

  /// Fill style of the text emphasis mark, if present.
  final VideoSubtitleEmphasisFill? emphasisFill;

  /// Placement of the text emphasis mark relative to the text.
  final VideoSubtitleAnnotationPosition? emphasisPosition;

  /// Whether text should be laid out horizontally inside a vertical cue.
  final bool isHorizontalInVerticalContext;

  /// Speaker/voice name tag attached by formats such as WebVTT `<v>`, if any.
  final String? voiceName;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoSubtitleSpan &&
            runtimeType == other.runtimeType &&
            start == other.start &&
            end == other.end &&
            isBold == other.isBold &&
            isItalic == other.isItalic &&
            isUnderline == other.isUnderline &&
            isStrikethrough == other.isStrikethrough &&
            foregroundColor == other.foregroundColor &&
            backgroundColor == other.backgroundColor &&
            relativeFontSize == other.relativeFontSize &&
            absoluteFontSize == other.absoluteFontSize &&
            isFontSizeDip == other.isFontSizeDip &&
            fontFamily == other.fontFamily &&
            isSuperscript == other.isSuperscript &&
            isSubscript == other.isSubscript &&
            rubyText == other.rubyText &&
            rubyPosition == other.rubyPosition &&
            emphasisShape == other.emphasisShape &&
            emphasisFill == other.emphasisFill &&
            emphasisPosition == other.emphasisPosition &&
            isHorizontalInVerticalContext == other.isHorizontalInVerticalContext &&
            voiceName == other.voiceName;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    start,
    end,
    isBold,
    isItalic,
    isUnderline,
    isStrikethrough,
    foregroundColor,
    backgroundColor,
    relativeFontSize,
    absoluteFontSize,
    isFontSizeDip,
    fontFamily,
    isSuperscript,
    isSubscript,
    rubyText,
    rubyPosition,
    emphasisShape,
    emphasisFill,
    emphasisPosition,
    isHorizontalInVerticalContext,
    voiceName,
  ]);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoSubtitleSpan')}('
      'start: $start, '
      'end: $end, '
      'isBold: $isBold, '
      'isItalic: $isItalic, '
      'isUnderline: $isUnderline, '
      'isStrikethrough: $isStrikethrough, '
      'foregroundColor: $foregroundColor, '
      'backgroundColor: $backgroundColor)';
}

/// Represents a synchronized subtitle cue emitted by the native player,
/// carrying text, inline formatting spans, layout metrics, or bitmap imagery.
@immutable
class VideoSubtitleCue {
  /// Constructs a [VideoSubtitleCue].
  const VideoSubtitleCue({
    this.text,
    this.spans = const <VideoSubtitleSpan>[],
    this.bitmapPngBytes,
    this.bitmapWidth,
    this.bitmapHeightPx,
    this.textAlignment,
    this.multiRowAlignment,
    this.line,
    this.lineType,
    this.lineAnchor,
    this.position,
    this.positionAnchor,
    this.size,
    this.bitmapHeight,
    this.windowColor,
    this.textSizeType,
    this.textSize,
    this.verticalType,
    this.shearDegrees = 0.0,
    this.zIndex = 0,
  });

  /// Plain cue text, or `null` for bitmap-only cues.
  final String? text;

  /// Inline formatting spans over [text].
  final List<VideoSubtitleSpan> spans;

  /// PNG-encoded bitmap image for image-based subtitle tracks (PGS/DVB/VobSub).
  final Uint8List? bitmapPngBytes;

  /// Intrinsic pixel width of [bitmapPngBytes], if available.
  final int? bitmapWidth;

  /// Intrinsic pixel height of [bitmapPngBytes], if available.
  final int? bitmapHeightPx;

  /// Horizontal alignment of text within the cue box.
  final VideoSubtitleAlignment? textAlignment;

  /// Alignment of multiple lines inside the cue box.
  final VideoSubtitleAlignment? multiRowAlignment;

  /// Vertical position coordinate interpreted according to [lineType].
  final double? line;

  /// How [line] is interpreted (fractional viewport height or line number).
  final VideoSubtitleLineType? lineType;

  /// Edge of the cue box anchored at [line].
  final VideoSubtitleAnchorType? lineAnchor;

  /// Fractional horizontal position (`0.0` to `1.0`) within the viewport.
  final double? position;

  /// Edge of the cue box anchored at [position].
  final VideoSubtitleAnchorType? positionAnchor;

  /// Fractional cue width (or height for vertical cues) within the viewport.
  final double? size;

  /// Fractional height of a bitmap cue relative to the viewport height.
  final double? bitmapHeight;

  /// Window background color as an unsigned 32-bit ARGB integer, if set.
  final int? windowColor;

  /// Unit type for [textSize].
  final VideoSubtitleTextSizeType? textSizeType;

  /// Suggested cue text size interpreted according to [textSizeType].
  final double? textSize;

  /// Vertical writing orientation, or `null` for horizontal text.
  final VideoSubtitleVerticalType? verticalType;

  /// Shear/slant angle in degrees applied to the cue text.
  final double shearDegrees;

  /// Stacking z-index order when multiple cues overlap.
  final int zIndex;

  /// Whether this cue contains non-empty text.
  bool get hasText => text != null && text!.isNotEmpty;

  /// Whether this cue contains encoded bitmap image data.
  bool get hasBitmap => bitmapPngBytes != null && bitmapPngBytes!.isNotEmpty;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is VideoSubtitleCue &&
            runtimeType == other.runtimeType &&
            text == other.text &&
            listEquals(spans, other.spans) &&
            listEquals(bitmapPngBytes, other.bitmapPngBytes) &&
            bitmapWidth == other.bitmapWidth &&
            bitmapHeightPx == other.bitmapHeightPx &&
            textAlignment == other.textAlignment &&
            multiRowAlignment == other.multiRowAlignment &&
            line == other.line &&
            lineType == other.lineType &&
            lineAnchor == other.lineAnchor &&
            position == other.position &&
            positionAnchor == other.positionAnchor &&
            size == other.size &&
            bitmapHeight == other.bitmapHeight &&
            windowColor == other.windowColor &&
            textSizeType == other.textSizeType &&
            textSize == other.textSize &&
            verticalType == other.verticalType &&
            shearDegrees == other.shearDegrees &&
            zIndex == other.zIndex;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    text,
    Object.hashAll(spans),
    bitmapPngBytes == null ? null : Object.hashAll(bitmapPngBytes!),
    bitmapWidth,
    bitmapHeightPx,
    textAlignment,
    multiRowAlignment,
    line,
    lineType,
    lineAnchor,
    position,
    positionAnchor,
    size,
    bitmapHeight,
    windowColor,
    textSizeType,
    textSize,
    verticalType,
    shearDegrees,
    zIndex,
  ]);

  @override
  String toString() =>
      '${objectRuntimeType(this, 'VideoSubtitleCue')}('
      'text: $text, '
      'spans: ${spans.length}, '
      'hasBitmap: $hasBitmap, '
      'line: $line, '
      'position: $position, '
      'size: $size, '
      'zIndex: $zIndex)';
}
