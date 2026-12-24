import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

// كل لاعب كيرجع بالسطور ديالو وبتصويرة بطاقتو بوحدها
Future<List<(List<TextLine>, String)>> cropCards(RecognizedText text, String path) async {
  final lines = [for (final b in text.blocks) ...b.lines];
  final anchors = lines
      .where((l) => l.text.toLowerCase().contains('playsty'))
      .map((l) => l.boundingBox.center)
      .toList();
  if (anchors.length < 2) return [(lines, path)];

  var w = double.infinity;
  for (final a in anchors) {
    for (final b in anchors) {
      final dx = (a.dx - b.dx).abs();
      if ((a.dy - b.dy).abs() < 40 && dx > 40) w = min(w, dx);
    }
  }
  if (w == double.infinity) return [(lines, path)];

  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final image = (await codec.getNextFrame()).image;
  final full = ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble());
  final out = <(List<TextLine>, String)>[];
  for (var i = 0; i < anchors.length; i++) {
    final a = anchors[i];
    final area = ui.Rect.fromLTRB(a.dx - w / 2, a.dy - 1.17 * w,
            a.dx + w / 2, a.dy + 0.88 * w)
        .intersect(full);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawImageRect(image, area, ui.Offset.zero & area.size, ui.Paint());
    final card = await recorder
        .endRecording()
        .toImage(area.width.round(), area.height.round());
    final png = await card.toByteData(format: ui.ImageByteFormat.png);
    final file = '${path}_$i.png';
    await File(file).writeAsBytes(png!.buffer.asUint8List());
    out.add((lines.where((l) => area.contains(l.boundingBox.center)).toList(), file));
  }
  return out;
}
