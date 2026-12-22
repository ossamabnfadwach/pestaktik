import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const MaterialApp(home: Home()));

class Player {
  Player(this.name, this.position, this.rating);
  final String name, position;
  final int rating;
  String get data => '$name|$position|$rating';
}

const similar = {
  'GK': <String>[],
  'CB': ['LB', 'RB', 'DMF'],
  'LB': ['RB', 'CB'],
  'RB': ['LB', 'CB'],
  'DMF': ['CMF', 'CB'],
  'CMF': ['DMF', 'AMF'],
  'AMF': ['CMF', 'SS'],
  'LMF': ['LWF', 'RMF'],
  'RMF': ['RWF', 'LMF'],
  'LWF': ['LMF', 'RWF', 'SS'],
  'RWF': ['RMF', 'LWF', 'SS'],
  'SS': ['CF', 'AMF'],
  'CF': ['SS'],
};

const formations = {
  '4-3-3': ['GK', 'LB', 'CB', 'CB', 'RB', 'DMF', 'CMF', 'CMF', 'LWF', 'CF', 'RWF'],
  '4-4-2': ['GK', 'LB', 'CB', 'CB', 'RB', 'LMF', 'CMF', 'CMF', 'RMF', 'CF', 'CF'],
  '4-2-3-1': ['GK', 'LB', 'CB', 'CB', 'RB', 'DMF', 'DMF', 'LMF', 'AMF', 'RMF', 'CF'],
};

Player? parse(String text) {
  final lines = text.split('\n').map((l) => l.trim()).toList();
  final p = lines.indexWhere(similar.containsKey);
  if (p < 0 || p + 1 >= lines.length) return null;
  for (final l in lines) {
    final n = int.tryParse(l);
    if (n != null && n >= 40 && n <= 120) {
      return Player(lines[p + 1], lines[p], n);
    }
  }
  return null;
}

// Players out of their position lose 5 points
(List<Player?>, int) lineup(List<String> slots, List<Player> squad) {
  final options = <(int, int, Player)>[];
  for (var i = 0; i < slots.length; i++) {
    for (final p in squad) {
      if (p.position == slots[i]) {
        options.add((p.rating, i, p));
      } else if (similar[slots[i]]!.contains(p.position)) {
        options.add((p.rating - 5, i, p));
      }
    }
  }
  options.sort((a, b) => b.$1.compareTo(a.$1));
  final team = List<Player?>.filled(slots.length, null);
  final used = <String>{};
  var total = 0;
  for (final (score, i, p) in options) {
    if (team[i] == null && !used.contains(p.name)) {
      team[i] = p;
      used.add(p.name);
      total += 1000 + score;
    }
  }
  return (team, total);
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Player> squad = [];

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList('squad') ?? [];
    setState(() {
      squad = saved.map((s) {
        final v = s.split('|');
        return Player(v[0], v[1], int.parse(v[2]));
      }).toList();
    });
  }

  Future<void> save() async {
    squad.sort((a, b) => b.rating.compareTo(a.rating));
    setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('squad', squad.map((p) => p.data).toList());
  }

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
      } else if (!squad.any((p) => p.data == player.data)) {
        squad.add(player);
      }
    }
    await reader.close();
    await save();
    if (mounted && failed > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('ما تقراوش $failed ديال البطاقات')));
    }
  }

  Widget team() {
    var name = '';
    var slots = <String>[];
    var players = <Player?>[];
    var best = -1;
    for (final f in formations.entries) {
      final (t, total) = lineup(f.value, squad);
      if (total > best) {
        best = total;
        name = f.key;
        slots = f.value;
        players = t;
      }
    }
    return ListView(children: [
      ListTile(title: Text('أحسن تشكيلة: $name')),
      for (var i = 0; i < slots.length; i++)
        ListTile(
          leading: CircleAvatar(child: Text(slots[i])),
          title: Text(players[i]?.name ?? 'خاوي'),
          trailing: Text('${players[i]?.rating ?? ''}'),
        ),
    ]);
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: Text('PEStaktik (${squad.length})'),
            bottom: const TabBar(
                tabs: [Tab(text: 'اللاعبين'), Tab(text: 'التشكيلة')]),
          ),
          body: TabBarView(children: [
            ListView(children: [
              for (final p in squad)
                ListTile(
                  leading: CircleAvatar(child: Text('${p.rating}')),
                  title: Text(p.name),
                  subtitle: Text(p.position),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    onPressed: () {
                      squad.remove(p);
                      save();
                    },
                  ),
                ),
            ]),
            team(),
          ]),
          floatingActionButton: FloatingActionButton(
            onPressed: pick,
            child: const Icon(Icons.add_photo_alternate),
          ),
        ),
      );
}
