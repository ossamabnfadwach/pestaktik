import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

void main() => runApp(const MaterialApp(home: Home()));

class Player {
  Player(this.name, this.position, this.rating);
  final String name, position;
  final int rating;
}

const positions = [
  'GK', 'CB', 'LB', 'RB', 'DMF', 'CMF', 'LMF', 'RMF',
  'AMF', 'LWF', 'RWF', 'SS', 'CF'
];

Player? parse(String text) {
  final lines = text.split('\n').map((l) => l.trim()).toList();
  final p = lines.indexWhere(positions.contains);
  if (p < 0 || p + 1 >= lines.length) return null;
  for (final l in lines) {
    final n = int.tryParse(l);
    if (n != null && n >= 40 && n <= 120) {
      return Player(lines[p + 1], lines[p], n);
    }
  }
  return null;
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final squad = <Player>[];

  Future<void> pick() async {
    final images = await ImagePicker().pickMultiImage();
    if (images.isEmpty) return;
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    var failed = 0;
    for (final img in images) {
      final result =
          await reader.processImage(InputImage.fromFilePath(img.path));
      final player = parse(result.text);
      if (player == null) {
        failed++;
      } else {
        squad.add(player);
      }
    }
    await reader.close();
    squad.sort((a, b) => b.rating.compareTo(a.rating));
    if (!mounted) return;
    setState(() {});
    if (failed > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ما تقراوش $failed ديال البطاقات')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text('PEStaktik (${squad.length})')),
        body: ListView(
          children: [
            for (final p in squad)
              ListTile(
                leading: CircleAvatar(child: Text('${p.rating}')),
                title: Text(p.name),
                subtitle: Text(p.position),
              ),
          ],
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: pick,
          child: const Icon(Icons.add_photo_alternate),
        ),
      );
}
