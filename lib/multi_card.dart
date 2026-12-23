import 'dart:math';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

List<List<TextLine>> splitCards(RecognizedText text) {
  final lines = [for (final b in text.blocks) ...b.lines];
  final anchors = lines
      .where((l) => l.text.toLowerCase().contains('playsty'))
      .map((l) => l.boundingBox.center)
      .toList();
  if (anchors.length < 2) return [lines];

  var w = double.infinity;
  for (final a in anchors) {
    for (final b in anchors) {
      final dx = (a.dx - b.dx).abs();
      if ((a.dy - b.dy).abs() < 40 && dx > 40) w = min(w, dx);
    }
  }
  if (w == double.infinity) return [lines];

  return [
    for (final a in anchors)
      lines.where((l) {
        final c = l.boundingBox.center;
        return (c.dx - a.dx).abs() < w / 2 &&
            c.dy > a.dy - 1.17 * w &&
            c.dy < a.dy + 0.88 * w;
      }).toList()
  ];
}
