import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Wraps like [Text], but shrinks the font so a long word is never broken in
/// the middle.
class WordSafeText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final int maxLines;
  final TextAlign textAlign;

  const WordSafeText(
    this.text, {
    super.key,
    required this.style,
    this.maxLines = 2,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final resolved = DefaultTextStyle.of(context).style.merge(style);
        final scaler = MediaQuery.textScalerOf(context);
        var widest = 0.0;
        for (final word in text.split(RegExp(r'\s+'))) {
          final painter = TextPainter(
            text: TextSpan(text: word, style: resolved),
            textDirection: Directionality.of(context),
            textScaler: scaler,
          )..layout();
          widest = math.max(widest, painter.width);
          painter.dispose();
        }
        final size = resolved.fontSize ?? 14;
        // A hair under the exact ratio, to absorb rounding.
        final fit = widest > constraints.maxWidth
            ? size * constraints.maxWidth / widest * 0.97
            : size;
        return Text(
          text,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          textAlign: textAlign,
          style: style.copyWith(fontSize: fit),
        );
      },
    );
  }
}
