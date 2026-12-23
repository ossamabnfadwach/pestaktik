import 'dart:math';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

List<String> splitCards(RecognizedText text) {
  final lines = text.blocks.expand((b) => b.lines).toList();
  final anchors = lines
      .where((l) => l.text.toLowerCase().contains('playsty'))
      .map((l) => l.boundingBox.center)
      .toList();
  if (anchors.length < 2) return [text.text];

  double w = double.infinity;
  for (final a in anchors) {
    for (final b in anchors) {
      final dx = (a.dx - b.dx).abs();
      if ((a.dy - b.dy).abs() < 40 && dx > 40) w = min(w, dx);
    }
  }
  if (w == double.infinity) return [text.text];

  anchors.sort((a, b) => (a.dy - b.dy).abs() < 40
      ? a.dx.compareTo(b.dx)
      : a.dy.compareTo(b.dy));

  return anchors.map((a) {
    final out = <String>[];
    for (final line in lines) {
      final words = line.elements.where((e) {
        final c = e.boundingBox.center;
        return (c.dx - a.dx).abs() < w / 2 &&
            c.dy > a.dy - 1.17 * w &&
            c.dy < a.dy + 0.88 * w;
      });
      if (words.isNotEmpty) out.add(words.map((e) => e.text).join(' '));
    }
    return out.join('\n');
  }).toList();
}
