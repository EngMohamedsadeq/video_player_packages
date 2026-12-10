// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:video_player_extended_platform_interface/video_player_platform_interface.dart'
    as platform_interface;

import '../video_player.dart';

class _ResolvedSegment {
  const _ResolvedSegment({
    required this.text,
    required this.style,
    required this.isSuperscript,
    required this.isSubscript,
    required this.rubyText,
    required this.rubyPosition,
    required this.emphasisShape,
    required this.emphasisFill,
    required this.emphasisPosition,
    required this.isHorizontalInVerticalContext,
  });

  final String text;
  final TextStyle style;
  final bool isSuperscript;
  final bool isSubscript;
  final String? rubyText;
  final platform_interface.VideoSubtitleAnnotationPosition? rubyPosition;
  final platform_interface.VideoSubtitleEmphasisShape? emphasisShape;
  final platform_interface.VideoSubtitleEmphasisFill? emphasisFill;
  final platform_interface.VideoSubtitleAnnotationPosition? emphasisPosition;
  final bool isHorizontalInVerticalContext;

  bool get hasAdvancedSpanWidget =>
      isSuperscript ||
      isSubscript ||
      (rubyText != null && rubyText!.isNotEmpty) ||
      (emphasisShape != null &&
          emphasisShape != platform_interface.VideoSubtitleEmphasisShape.none);
}

List<_ResolvedSegment> _resolveStyledSegments(
  String text,
  List<platform_interface.VideoSubtitleSpan> spans, {
  TextStyle? baseStyle,
}) {
  if (text.isEmpty) {
    return const <_ResolvedSegment>[];
  }
  final int length = text.length;
  final boundaries = <int>{0, length};
  for (final platform_interface.VideoSubtitleSpan span in spans) {
    final int start = span.start.clamp(0, length);
    final int end = span.end.clamp(0, length);
    if (end > start) {
      boundaries.add(start);
      boundaries.add(end);
    }
  }

  final List<int> points = boundaries.toList()..sort();
  final double baseFontSize = baseStyle?.fontSize ?? 16.0;
  final segments = <_ResolvedSegment>[];

  for (var i = 0; i < points.length - 1; i++) {
    final int segStart = points[i];
    final int segEnd = points[i + 1];
    if (segEnd <= segStart) {
      continue;
    }

    var isBold = false;
    var isItalic = false;
    var isUnderline = false;
    var isStrikethrough = false;
    Color? foregroundColor;
    Color? backgroundColor;
    double? relativeFontSize;
    double? absoluteFontSize;
    String? fontFamily;
    var isSuperscript = false;
    var isSubscript = false;
    String? rubyText;
    platform_interface.VideoSubtitleAnnotationPosition? rubyPosition;
    platform_interface.VideoSubtitleEmphasisShape? emphasisShape;
    platform_interface.VideoSubtitleEmphasisFill? emphasisFill;
    platform_interface.VideoSubtitleAnnotationPosition? emphasisPosition;
    var isHorizontalInVerticalContext = false;

    for (final platform_interface.VideoSubtitleSpan span in spans) {
      if (span.start <= segStart && span.end >= segEnd) {
        if (span.isBold) isBold = true;
        if (span.isItalic) isItalic = true;
        if (span.isUnderline) isUnderline = true;
        if (span.isStrikethrough) isStrikethrough = true;
        if (span.foregroundColor != null) {
          foregroundColor = Color(span.foregroundColor!);
        }
        if (span.backgroundColor != null) {
          backgroundColor = Color(span.backgroundColor!);
        }
        if (span.relativeFontSize != null) {
          relativeFontSize =
              (relativeFontSize ?? 1.0) * span.relativeFontSize!;
        }
        if (span.absoluteFontSize != null) {
          absoluteFontSize = span.absoluteFontSize;
        }
        if (span.fontFamily != null && span.fontFamily!.isNotEmpty) {
          fontFamily = span.fontFamily;
        }
        if (span.isSuperscript) isSuperscript = true;
        if (span.isSubscript) isSubscript = true;
        if (span.rubyText != null && span.rubyText!.isNotEmpty) {
          rubyText = span.rubyText;
          rubyPosition = span.rubyPosition;
        }
        if (span.emphasisShape != null &&
            span.emphasisShape !=
                platform_interface.VideoSubtitleEmphasisShape.none) {
          emphasisShape = span.emphasisShape;
          emphasisFill = span.emphasisFill;
          emphasisPosition = span.emphasisPosition;
        }
        if (span.isHorizontalInVerticalContext) {
          isHorizontalInVerticalContext = true;
        }
      }
    }

    final decorations = <TextDecoration>[
      if (isUnderline) TextDecoration.underline,
      if (isStrikethrough) TextDecoration.lineThrough,
    ];

    double? effectiveFontSize = absoluteFontSize ?? baseStyle?.fontSize;
    if (relativeFontSize != null) {
      effectiveFontSize =
          (effectiveFontSize ?? baseFontSize) * relativeFontSize;
    }

    final fontFeatures = <FontFeature>[
      if (isSuperscript) const FontFeature.superscripts(),
      if (isSubscript) const FontFeature.subscripts(),
    ];

    final TextStyle segmentStyle = (baseStyle ?? const TextStyle()).copyWith(
      fontWeight: isBold ? FontWeight.bold : null,
      fontStyle: isItalic ? FontStyle.italic : null,
      decoration:
          decorations.isEmpty ? null : TextDecoration.combine(decorations),
      color: foregroundColor,
      backgroundColor: backgroundColor,
      fontSize: effectiveFontSize,
      fontFamily: fontFamily,
      fontFeatures: fontFeatures.isEmpty ? null : fontFeatures,
    );

    segments.add(
      _ResolvedSegment(
        text: text.substring(segStart, segEnd),
        style: segmentStyle,
        isSuperscript: isSuperscript,
        isSubscript: isSubscript,
        rubyText: rubyText,
        rubyPosition: rubyPosition,
        emphasisShape: emphasisShape,
        emphasisFill: emphasisFill,
        emphasisPosition: emphasisPosition,
        isHorizontalInVerticalContext: isHorizontalInVerticalContext,
      ),
    );
  }

  return segments;
}

List<platform_interface.VideoSubtitleSpan> _sliceSpansForRange(
  List<platform_interface.VideoSubtitleSpan> spans,
  int rangeStart,
  int rangeEnd,
) {
  final sliced = <platform_interface.VideoSubtitleSpan>[];
  for (final platform_interface.VideoSubtitleSpan span in spans) {
    final int overlapStart = math.max(span.start, rangeStart);
    final int overlapEnd = math.min(span.end, rangeEnd);
    if (overlapEnd <= overlapStart) {
      continue;
    }
    sliced.add(
      platform_interface.VideoSubtitleSpan(
        start: overlapStart - rangeStart,
        end: overlapEnd - rangeStart,
        isBold: span.isBold,
        isItalic: span.isItalic,
        isUnderline: span.isUnderline,
        isStrikethrough: span.isStrikethrough,
        foregroundColor: span.foregroundColor,
        backgroundColor: span.backgroundColor,
        relativeFontSize: span.relativeFontSize,
        absoluteFontSize: span.absoluteFontSize,
        isFontSizeDip: span.isFontSizeDip,
        fontFamily: span.fontFamily,
        isSuperscript: span.isSuperscript,
        isSubscript: span.isSubscript,
        rubyText: span.rubyText,
        rubyPosition: span.rubyPosition,
        emphasisShape: span.emphasisShape,
        emphasisFill: span.emphasisFill,
        emphasisPosition: span.emphasisPosition,
        isHorizontalInVerticalContext: span.isHorizontalInVerticalContext,
        voiceName: span.voiceName,
      ),
    );
  }
  return sliced;
}

InlineSpan _buildInlineSpanForSegment(_ResolvedSegment segment) {
  if (!segment.hasAdvancedSpanWidget) {
    return TextSpan(text: segment.text, style: segment.style);
  }

  final double fontSize = segment.style.fontSize ?? 16.0;
  final Color inkColor = segment.style.color ?? Colors.white;

  if (segment.rubyText != null && segment.rubyText!.isNotEmpty) {
    final Widget baseWidget = Text(segment.text, style: segment.style);
    final Widget rubyWidget = Text(
      segment.rubyText!,
      style: segment.style.copyWith(fontSize: (fontSize * 0.55).clamp(8.0, 22.0)),
    );
    final bool placeAfter =
        segment.rubyPosition ==
        platform_interface.VideoSubtitleAnnotationPosition.after;
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: placeAfter
            ? <Widget>[baseWidget, rubyWidget]
            : <Widget>[rubyWidget, baseWidget],
      ),
    );
  }

  if (segment.emphasisShape != null &&
      segment.emphasisShape !=
          platform_interface.VideoSubtitleEmphasisShape.none) {
    final bool placeAfter =
        segment.emphasisPosition ==
        platform_interface.VideoSubtitleAnnotationPosition.after;
    final bool filled =
        segment.emphasisFill !=
        platform_interface.VideoSubtitleEmphasisFill.open;
    final double markSize = (fontSize * 0.24).clamp(4.0, 10.0);
    return WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final int rune in segment.text.runes)
            _buildCharacterWithEmphasis(
              char: String.fromCharCode(rune),
              style: segment.style,
              shape: segment.emphasisShape!,
              filled: filled,
              markSize: markSize,
              placeAfter: placeAfter,
              color: inkColor,
            ),
        ],
      ),
    );
  }

  // Superscript or subscript baseline shift with proportional font scaling so
  // fonts lacking OpenType `sups`/`subs` feature tables still render visibly.
  final double scaledSize = (fontSize * 0.72).clamp(9.0, fontSize);
  final double verticalShift = segment.isSuperscript
      ? -(fontSize * 0.28)
      : (fontSize * 0.16);
  return WidgetSpan(
    alignment: PlaceholderAlignment.baseline,
    baseline: TextBaseline.alphabetic,
    child: Transform.translate(
      offset: Offset(0.0, verticalShift),
      child: Text(
        segment.text,
        style: segment.style.copyWith(fontSize: scaledSize),
      ),
    ),
  );
}

Widget _buildCharacterWithEmphasis({
  required String char,
  required TextStyle style,
  required platform_interface.VideoSubtitleEmphasisShape shape,
  required bool filled,
  required double markSize,
  required bool placeAfter,
  required Color color,
}) {
  if (char.trim().isEmpty) {
    return Text(char, style: style);
  }
  final Widget mark = SizedBox(
    width: markSize + 2.0,
    height: markSize + 2.0,
    child: CustomPaint(
      painter: _EmphasisMarkPainter(
        shape: shape,
        filled: filled,
        color: color,
      ),
    ),
  );
  final Widget text = Text(char, style: style);
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: placeAfter ? <Widget>[text, mark] : <Widget>[mark, text],
  );
}

class _EmphasisMarkPainter extends CustomPainter {
  const _EmphasisMarkPainter({
    required this.shape,
    required this.filled,
    required this.color,
  });

  final platform_interface.VideoSubtitleEmphasisShape shape;
  final bool filled;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..isAntiAlias = true
      ..style = filled ? PaintingStyle.fill : PaintingStyle.stroke
      ..strokeWidth = 1.2;

    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = math.min(size.width, size.height) / 2;

    switch (shape) {
      case platform_interface.VideoSubtitleEmphasisShape.dot:
        canvas.drawCircle(center, radius * 0.55, paint);
      case platform_interface.VideoSubtitleEmphasisShape.circle:
        canvas.drawCircle(center, radius * 0.85, paint);
      case platform_interface.VideoSubtitleEmphasisShape.sesame:
        final path = Path()
          ..moveTo(center.dx + radius * 0.4, center.dy - radius * 0.85)
          ..quadraticBezierTo(
            center.dx - radius * 0.4,
            center.dy,
            center.dx - radius * 0.3,
            center.dy + radius * 0.85,
          )
          ..quadraticBezierTo(
            center.dx + radius * 0.45,
            center.dy + radius * 0.1,
            center.dx + radius * 0.4,
            center.dy - radius * 0.85,
          );
        canvas.drawPath(path, paint);
      case platform_interface.VideoSubtitleEmphasisShape.none:
        break;
    }
  }

  @override
  bool shouldRepaint(covariant _EmphasisMarkPainter oldDelegate) {
    return shape != oldDelegate.shape ||
        filled != oldDelegate.filled ||
        color != oldDelegate.color;
  }
}

/// Adds Flutter [TextSpan] conversion support to [platform_interface.VideoSubtitleCue].
extension VideoSubtitleCueFormatting on platform_interface.VideoSubtitleCue {
  /// Builds a styled [TextSpan] representing [text] and its formatting [spans],
  /// merged onto [baseStyle].
  ///
  /// Returns an empty [TextSpan] when [text] is `null` or empty.
  TextSpan toTextSpan({TextStyle? baseStyle}) {
    final String? cueText = text;
    if (cueText == null || cueText.isEmpty) {
      return const TextSpan(text: '');
    }
    if (spans.isEmpty) {
      return TextSpan(text: cueText, style: baseStyle);
    }
    final List<_ResolvedSegment> segments = _resolveStyledSegments(
      cueText,
      spans,
      baseStyle: baseStyle,
    );
    return TextSpan(
      style: baseStyle,
      children: segments.map(_buildInlineSpanForSegment).toList(),
    );
  }
}

/// Renders synchronized embedded subtitle cues from [controller] on top of a
/// video viewport, supporting formatted text cues (including ruby, emphasis,
/// vertical layout, and multi-row alignment) as well as bitmap image cues.
///
/// Rebuilds only when [VideoPlayerValue.subtitleCues] changes rather than on
/// every playback position tick. External [ClosedCaption] rendering remains
/// independent.
class VideoSubtitleView extends StatefulWidget {
  /// Creates a [VideoSubtitleView] displaying embedded cues from [controller].
  const VideoSubtitleView(
    this.controller, {
    super.key,
    this.textStyle,
    this.backgroundColor,
    this.padding = const EdgeInsets.symmetric(horizontal: 16.0, vertical: 20.0),
  });

  /// The controller providing [VideoPlayerValue.subtitleCues].
  final VideoPlayerController controller;

  /// Base text style applied to text subtitle cues before inline spans.
  final TextStyle? textStyle;

  /// Default background color behind text cues when the cue itself does not
  /// specify [platform_interface.VideoSubtitleCue.windowColor].
  final Color? backgroundColor;

  /// Padding around the default bottom-aligned subtitle region.
  final EdgeInsets padding;

  @override
  State<VideoSubtitleView> createState() => _VideoSubtitleViewState();
}

class _VideoSubtitleViewState extends State<VideoSubtitleView> {
  late List<platform_interface.VideoSubtitleCue> _cues;

  @override
  void initState() {
    super.initState();
    _cues = widget.controller.value.subtitleCues;
    widget.controller.addListener(_onControllerUpdated);
  }

  @override
  void didUpdateWidget(covariant VideoSubtitleView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerUpdated);
      _cues = widget.controller.value.subtitleCues;
      widget.controller.addListener(_onControllerUpdated);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    super.dispose();
  }

  void _onControllerUpdated() {
    final List<platform_interface.VideoSubtitleCue> nextCues =
        widget.controller.value.subtitleCues;
    if (!listEquals(nextCues, _cues)) {
      setState(() {
        _cues = nextCues;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_cues.isEmpty) {
      return const SizedBox.shrink();
    }

    final List<platform_interface.VideoSubtitleCue> orderedCues =
        List<platform_interface.VideoSubtitleCue>.of(_cues)
          ..sort((a, b) => a.zIndex.compareTo(b.zIndex));

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double viewportWidth = constraints.maxWidth;
          final double viewportHeight = constraints.maxHeight;
          if (!viewportWidth.isFinite ||
              !viewportHeight.isFinite ||
              viewportWidth <= 0 ||
              viewportHeight <= 0) {
            return const SizedBox.shrink();
          }

          return Stack(
            fit: StackFit.expand,
            children: <Widget>[
              for (final platform_interface.VideoSubtitleCue cue in orderedCues)
                _buildCueWidget(context, cue, viewportWidth, viewportHeight),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCueWidget(
    BuildContext context,
    platform_interface.VideoSubtitleCue cue,
    double viewportWidth,
    double viewportHeight,
  ) {
    final Widget content;
    final double resolvedFontSize = _resolveFontSize(cue, viewportHeight);
    if (cue.hasBitmap) {
      content = Image.memory(
        cue.bitmapPngBytes!,
        fit: BoxFit.contain,
        gaplessPlayback: true,
      );
    } else if (cue.hasText) {
      final TextStyle effectiveBaseStyle = (widget.textStyle ??
              DefaultTextStyle.of(context).style.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w500,
                height: 1.3,
              ))
          .copyWith(fontSize: resolvedFontSize);

      final Color windowBg = cue.windowColor != null
          ? Color(cue.windowColor!)
          : widget.backgroundColor ?? const Color(0xB8000000);

      final Widget innerText = _buildFormattedTextContent(
        context,
        cue,
        effectiveBaseStyle,
      );

      Widget textWidget = DecoratedBox(
        decoration: BoxDecoration(
          color: windowBg,
          borderRadius: BorderRadius.circular(4.0),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 3.0),
          child: innerText,
        ),
      );

      if (cue.shearDegrees != 0.0) {
        textWidget = Transform(
          alignment: Alignment.center,
          transform: Matrix4.skewX(-cue.shearDegrees * math.pi / 180.0),
          child: textWidget,
        );
      }
      content = textWidget;
    } else {
      return const SizedBox.shrink();
    }

    final bool hasExplicitPosition = cue.line != null || cue.position != null;
    if (!hasExplicitPosition && !cue.hasBitmap) {
      return Padding(
        padding: widget.padding,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: cue.size != null
                  ? (viewportWidth * cue.size!.clamp(0.05, 1.0))
                  : viewportWidth * 0.9,
            ),
            child: content,
          ),
        ),
      );
    }

    return CustomSingleChildLayout(
      delegate: _CueLayoutDelegate(
        cue: cue,
        yFraction: _resolveVerticalFraction(
          cue,
          viewportHeight,
          resolvedFontSize,
        ),
      ),
      child: content,
    );
  }

  Widget _buildFormattedTextContent(
    BuildContext context,
    platform_interface.VideoSubtitleCue cue,
    TextStyle baseStyle,
  ) {
    final String cueText = cue.text!;
    if (cue.verticalType != null) {
      return _buildVerticalCue(cue, cueText, baseStyle);
    }

    final bool hasMultiLine = cueText.contains('\n');
    final platform_interface.VideoSubtitleAlignment? multiAlign =
        cue.multiRowAlignment;
    if (hasMultiLine &&
        multiAlign != null &&
        multiAlign != cue.textAlignment) {
      return _buildMultiRowCue(
        context,
        cueText,
        cue.spans,
        baseStyle,
        rowAlignment: _resolveTextAlign(context, multiAlign),
      );
    }

    return Text.rich(
      cue.toTextSpan(baseStyle: baseStyle),
      textAlign: _resolveTextAlign(context, cue.textAlignment ?? multiAlign),
    );
  }

  Widget _buildMultiRowCue(
    BuildContext context,
    String text,
    List<platform_interface.VideoSubtitleSpan> spans,
    TextStyle baseStyle, {
    required TextAlign rowAlignment,
  }) {
    final lineWidgets = <Widget>[];
    var offset = 0;
    for (final String line in text.split('\n')) {
      final int lineStart = offset;
      final int lineEnd = lineStart + line.length;
      offset = lineEnd + 1;

      final List<platform_interface.VideoSubtitleSpan> lineSpans =
          _sliceSpansForRange(spans, lineStart, lineEnd);
      final List<_ResolvedSegment> segments = _resolveStyledSegments(
        line,
        lineSpans,
        baseStyle: baseStyle,
      );
      lineWidgets.add(
        Text.rich(
          segments.isEmpty
              ? TextSpan(text: line, style: baseStyle)
              : TextSpan(
                  style: baseStyle,
                  children: segments.map(_buildInlineSpanForSegment).toList(),
                ),
          textAlign: rowAlignment,
        ),
      );
    }
    return IntrinsicWidth(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: lineWidgets,
      ),
    );
  }

  Widget _buildVerticalCue(
    platform_interface.VideoSubtitleCue cue,
    String text,
    TextStyle baseStyle,
  ) {
    final lines = text.split('\n');
    final lineColumns = <Widget>[];
    var offset = 0;

    for (final String line in lines) {
      final int lineStart = offset;
      final int lineEnd = lineStart + line.length;
      offset = lineEnd + 1;

      final List<platform_interface.VideoSubtitleSpan> lineSpans =
          _sliceSpansForRange(cue.spans, lineStart, lineEnd);
      final List<_ResolvedSegment> segments = _resolveStyledSegments(
        line,
        lineSpans,
        baseStyle: baseStyle,
      );

      final items = <Widget>[];
      if (segments.isEmpty) {
        for (final int rune in line.runes) {
          items.add(Text(String.fromCharCode(rune), style: baseStyle));
        }
      } else {
        for (final _ResolvedSegment seg in segments) {
          if (seg.hasAdvancedSpanWidget || seg.isHorizontalInVerticalContext) {
            items.add(
              Text.rich(_buildInlineSpanForSegment(seg)),
            );
          } else {
            for (final int rune in seg.text.runes) {
              items.add(Text(String.fromCharCode(rune), style: seg.style));
            }
          }
        }
      }

      lineColumns.add(
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: items,
        ),
      );
    }

    final orderedColumns =
        cue.verticalType == platform_interface.VideoSubtitleVerticalType.rightToLeft
            ? lineColumns.reversed.toList()
            : lineColumns;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: orderedColumns,
    );
  }

  double _resolveFontSize(
    platform_interface.VideoSubtitleCue cue,
    double viewportHeight,
  ) {
    final double? baseExplicit = widget.textStyle?.fontSize;
    final double? cueSize = cue.textSize;
    if (cueSize == null || cueSize <= 0) {
      return baseExplicit ?? (viewportHeight * 0.05).clamp(14.0, 28.0);
    }
    return switch (cue.textSizeType) {
      platform_interface.VideoSubtitleTextSizeType.absolute => cueSize,
      platform_interface.VideoSubtitleTextSizeType.fractional ||
      platform_interface.VideoSubtitleTextSizeType.fractionalIgnorePadding ||
      null => (viewportHeight * cueSize).clamp(12.0, 48.0),
    };
  }

  double _resolveVerticalFraction(
    platform_interface.VideoSubtitleCue cue,
    double viewportHeight,
    double resolvedFontSize,
  ) {
    final double? rawLine = cue.line;
    if (rawLine == null) {
      return 0.9;
    }
    if (cue.lineType == platform_interface.VideoSubtitleLineType.number) {
      final double lineStep = ((resolvedFontSize * 1.35) / viewportHeight)
          .clamp(0.04, 0.12);
      // Negative line numbers count upward from the bottom edge.
      if (rawLine < 0) {
        return (1.0 + (rawLine * lineStep)).clamp(0.05, 0.95);
      }
      return (rawLine * lineStep).clamp(0.05, 0.95);
    }
    return rawLine.clamp(0.0, 1.0);
  }

  TextAlign _resolveTextAlign(
    BuildContext context,
    platform_interface.VideoSubtitleAlignment? alignment,
  ) {
    final bool isRtl = Directionality.maybeOf(context) == TextDirection.rtl;
    return switch (alignment) {
      platform_interface.VideoSubtitleAlignment.normal =>
        isRtl ? TextAlign.right : TextAlign.left,
      platform_interface.VideoSubtitleAlignment.opposite =>
        isRtl ? TextAlign.left : TextAlign.right,
      platform_interface.VideoSubtitleAlignment.center || null =>
        TextAlign.center,
    };
  }
}

class _CueLayoutDelegate extends SingleChildLayoutDelegate {
  _CueLayoutDelegate({required this.cue, required this.yFraction});

  final platform_interface.VideoSubtitleCue cue;
  final double yFraction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double maxWidth = cue.size != null
        ? constraints.maxWidth * cue.size!.clamp(0.05, 1.0)
        : constraints.maxWidth * 0.92;
    final double maxHeight = cue.bitmapHeight != null
        ? constraints.maxHeight * cue.bitmapHeight!.clamp(0.02, 1.0)
        : constraints.maxHeight;
    return BoxConstraints(
      minWidth: cue.hasBitmap && cue.size != null ? maxWidth : 0.0,
      maxWidth: maxWidth,
      minHeight: cue.hasBitmap && cue.bitmapHeight != null ? maxHeight : 0.0,
      maxHeight: maxHeight,
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double xFraction = (cue.position ?? 0.5).clamp(0.0, 1.0);
    final double anchorX = switch (cue.positionAnchor) {
      platform_interface.VideoSubtitleAnchorType.start => 0.0,
      platform_interface.VideoSubtitleAnchorType.middle || null => 0.5,
      platform_interface.VideoSubtitleAnchorType.end => 1.0,
    };
    final double anchorY = switch (cue.lineAnchor) {
      platform_interface.VideoSubtitleAnchorType.start => 0.0,
      platform_interface.VideoSubtitleAnchorType.middle => 0.5,
      platform_interface.VideoSubtitleAnchorType.end => 1.0,
      null =>
        (cue.line == null ||
                (cue.lineType == platform_interface.VideoSubtitleLineType.number &&
                    cue.line! < 0))
            ? 1.0
            : 0.0,
    };

    final double rawX = (xFraction * size.width) - (anchorX * childSize.width);
    final double rawY = (yFraction * size.height) - (anchorY * childSize.height);
    final double maxX = math.max(0.0, size.width - childSize.width);
    final double maxY = math.max(0.0, size.height - childSize.height);
    return Offset(rawX.clamp(0.0, maxX), rawY.clamp(0.0, maxY));
  }

  @override
  bool shouldRelayout(covariant _CueLayoutDelegate oldDelegate) {
    return cue != oldDelegate.cue || yFraction != oldDelegate.yFraction;
  }
}
