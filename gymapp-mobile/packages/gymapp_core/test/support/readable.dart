import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The words (and icons) on screen that can hardly be told from what is behind them: a contrast under
/// [least] to 1. The accessibility rules ask 4.5 of normal text and 3 of large text and icons.
List<String> hardToRead(WidgetTester tester, {double least = 3}) => [
      for (final element in find.byType(RichText).evaluate())
        if (_contrast(element) case final contrast? when contrast < least)
          '«${(element.renderObject! as RenderParagraph).text.toPlainText()}» $contrast',
    ];

double? _contrast(Element words) {
  final span = (words.renderObject! as RenderParagraph).text;
  final color = _firstColor(span);
  if (color == null || span.toPlainText().trim().isEmpty) return null;
  final behind = _behind(words);
  final (a, b) = (Color.alphaBlend(color, behind).computeLuminance(), behind.computeLuminance());
  final (light, dark) = a > b ? (a, b) : (b, a);
  return (light + 0.05) / (dark + 0.05);
}

Color? _firstColor(InlineSpan span) {
  Color? found;
  span.visitChildren((s) {
    found = s.style?.color ?? span.style?.color;
    return found == null;
  });
  return found;
}

/// The fills between the words and the first one that lets nothing through.
Color _behind(Element words) {
  final fills = <Color>[];
  words.visitAncestorElements((e) {
    final fill = switch (e.widget) {
      DecoratedBox(decoration: BoxDecoration(:final color, :final gradient)) => color ?? gradient?.colors.first,
      ColoredBox(:final color) => color,
      Material(:final color, :final type) when type != MaterialType.transparency => color,
      _ => null,
    };
    if (fill != null) fills.add(fill);
    return fill == null || fill.a < 1;
  });
  return fills.reversed.fold(Colors.black, (behind, fill) => Color.alphaBlend(fill, behind));
}
