import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bg = Color(0xFF070E1F), panel = Color(0xFF111C36);
const gold = Color(0xFFD9B66F), blue = Color(0xFF3563F2);

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: bg,
        colorScheme: const ColorScheme.dark(primary: gold, surface: panel),
      ),
      builder: (c, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
      home: const Home(),
    ));

class Player {
  Player(this.name, this.position, this.rating);
  String name, position;
  int rating;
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

// position, x, y on the pitch
const back = [
  ('GK', 0.0, 0.96), ('LB', -0.9, 0.45), ('CB', -0.32, 0.58),
  ('CB', 0.32, 0.58), ('RB', 0.9, 0.45),
];
const formations = <String, List<(String, double, double)>>{
  '4-3-3': [...back, ('DMF', 0, 0.18), ('CMF', -0.55, -0.12), ('CMF', 0.55, -0.12),
    ('LWF', -0.85, -0.65), ('CF', 0, -0.85), ('RWF', 0.85, -0.65)],
  '4-4-2': [...back, ('LMF', -0.9, -0.2), ('CMF', -0.32, 0.05), ('CMF', 0.32, 0.05),
    ('RMF', 0.9, -0.2), ('CF', -0.35, -0.75), ('CF', 0.35, -0.75)],
  '4-2-3-1': [...back, ('DMF', -0.35, 0.15), ('DMF', 0.35, 0.15), ('LMF', -0.85, -0.35),
    ('AMF', 0, -0.35), ('RMF', 0.85, -0.35), ('CF', 0, -0.85)],
};

(List<Player?>, int) lineup(String f, List<Player> squad) {
  final slots = formations[f]!;
  final options = <(int, int, Player)>[];
  for (var i = 0; i < slots.length; i++) {
    for (final p in squad) {
      if (p.position == slots[i].$1) {
        options.add((p.rating, i, p));
      } else if (similar[slots[i].$1]!.contains(p.position)) {
        options.add((p.rating - 5, i, p));
      }
    }
  }
  options.sort((a, b) => b.$1.compareTo(a.$1));
  final team = List<Player?>.filled(11, null);
  final used = <String>{};
  var total = 0;
  for (final (score, i, p) in options) {
  if (team[i] == null && !used.contains(p.name.toLowerCase().replaceAll('é', 'e'))) {
      team[i] = p;
      used.add(p.name.toLowerCase().replaceAll('é', 'e'));
      total += 1000 + score;
    }
  }
  return (team, total);
}

Player? parse(RecognizedText result) {
  final lines = [for (final b in result.blocks) ...b.lines];
  lines.sort((a, b) => b.boundingBox.height.compareTo(a.boundingBox.height));
  final word = RegExp(r"^\p{L}[\p{L} .'-]{2,}$", unicode: true);
  String? name, position;
  int? rating;
  for (final line in lines) {
    final t = line.text.trim();
    final n = int.tryParse(t);
    if (n != null && n >= 40 && n <= 120) {
      rating ??= n;
    } else if (similar.containsKey(t)) {
      position ??= t;
    } else if (word.hasMatch(t)) {
      name ??= t;
    }
  }
  if (name == null || position == null || rating == null) return null;
  return Player(name, position, rating);
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  List<Player> squad = [];
  int tab = 0;
  String? chosen;
  bool busy = false;

  String get best => formations.keys.reduce(
      (a, b) => lineup(b, squad).$2 > lineup(a, squad).$2 ? b : a);
  String get formation => chosen ?? best;
  int get filled => lineup(formation, squad).$1.whereType<Player>().length;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      setState(() {
        squad = (prefs.getStringList('squad') ?? []).map((s) {
          final v = s.split('|');
          return Player(v[0], v[1], int.parse(v[2]));
        }).toList();
      });
    });
  }

  Future<void> save() async {
    squad.sort((a, b) => b.rating.compareTo(a.rating));
    setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('squad',
        squad.map((p) => '${p.name}|${p.position}|${p.rating}').toList());
  }

  void say(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> scan() async {
    final images = await ImagePicker().pickMultiImage();
    if (images.isEmpty) return;
    setState(() => busy = true);
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    var added = 0, failed = 0;
    for (final img in images) {
      final r = await reader.processImage(InputImage.fromFilePath(img.path));
      final p = parse(r);
      if (p == null) {
        failed++;
      } else if (!squad.any((s) => s.name == p.name && s.rating == p.rating)) {
        squad.add(p);
        added++;
      }
    }
    await reader.close();
    busy = false;
    await save();
    if (mounted) say('تزادو $added، ما تقراوش $failed');
  }

  Future<void> edit([Player? p]) async {
    final name = TextEditingController(text: p?.name);
    final rating = TextEditingController(text: p?.rating.toString());
    var pos = p?.position ?? 'CF';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          title: const Text('معلومات اللاعب'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'السمية')),
              TextField(controller: rating, keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'التقييم')),
              DropdownButton<String>(
                value: pos,
                isExpanded: true,
                items: [for (final k in similar.keys) DropdownMenuItem(value: k, child: Text(k))],
                onChanged: (v) => update(() => pos = v!),
              ),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('حفظ')),
          ],
        ),
      ),
    );
    final n = int.tryParse(rating.text);
    if (ok != true || n == null || name.text.trim().isEmpty) return;
    final clean = name.text.trim().replaceAll('|', '');
    if (p == null) {
      squad.add(Player(clean, pos, n));
    } else {
      p.name = clean;
      p.position = pos;
      p.rating = n;
    }
    await save();
  }

  Widget box(Widget child) => Container(
        padding: const EdgeInsets.all(16),
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
            color: panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white12)),
        child: child,
      );

  Widget button(String text, IconData icon, VoidCallback tap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(54)),
          onPressed: tap,
          icon: Icon(icon),
          label: Text(text),
        ),
      );

  Widget stat(String value, String label) => Expanded(
        child: box(Column(children: [
          Text(value, style: const TextStyle(fontSize: 28, color: gold, fontWeight: FontWeight.bold)),
          Text(label, style: const TextStyle(fontSize: 12)),
        ])),
      );

  Widget playerTile(Player p) => box(ListTile(
        contentPadding: EdgeInsets.zero,
        onTap: () => edit(p),
        leading: CircleAvatar(backgroundColor: gold, foregroundColor: bg, child: Text('${p.rating}')),
        title: Text(p.name),
        subtitle: Text(p.position),
        trailing: IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              squad.remove(p);
              save();
            }),
      ));

  Widget token(String pos, Player? p) => SizedBox(
        width: 66,
        child: GestureDetector(
          onTap: p == null ? null : () => edit(p),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: p == null ? Colors.black38 : gold,
              foregroundColor: p == null ? Colors.white : bg,
              child: Text(p == null ? '+' : '${p.rating}'),
            ),
            Text(p?.name.split(' ').last ?? pos,
                maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11)),
          ]),
        ),
      );

  List<Widget> home() => [
        box(Column(children: [
          const Icon(Icons.sports_soccer, size: 56, color: gold),
          Text(formation, textDirection: TextDirection.ltr,
              style: const TextStyle(fontSize: 46, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          button('ابنِ تشكيلتك', Icons.stadium, () => setState(() => tab = 3)),
        ])),
        Row(children: [
          stat('${squad.length}', 'اللاعبين'),
          const SizedBox(width: 8),
          stat('$filled/11', 'جاهزية الفريق'),
        ]),
        box(LinearProgressIndicator(value: filled / 11, minHeight: 10)),
        button('ماسح البطاقات', Icons.document_scanner, () => setState(() => tab = 2)),
      ];

  List<Widget> pitch() {
    final team = lineup(formation, squad).$1;
    final bench = squad.where((p) => !team.contains(p));
    return [
      Wrap(spacing: 8, children: [
        for (final f in [null, ...formations.keys])
          ChoiceChip(
            label: Text(f ?? 'تلقائي', textDirection: f == null ? null : TextDirection.ltr),
            selected: chosen == f,
            onSelected: (_) => setState(() => chosen = f),
          ),
      ]),
      const SizedBox(height: 12),
      Container(
        height: 480,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
            color: const Color(0xFF123F34),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white38, width: 2)),
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Stack(children: [
            const Center(child: Divider(color: Colors.white30)),
            Center(
              child: Container(
                width: 110, height: 110,
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white30)),
              ),
            ),
            for (final (i, s) in formations[formation]!.indexed)
              Align(alignment: Alignment(s.$2, s.$3), child: token(s.$1, team[i])),
          ]),
        ),
      ),
      const Padding(padding: EdgeInsets.all(12), child: Text('الاحتياط', style: TextStyle(color: gold))),
      ...bench.map(playerTile),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      home(),
      [
        button('زيد لاعب بيدك', Icons.person_add, () => edit()),
        ...squad.map(playerTile),
      ],
      [
        box(const Text('اختار صور بطاقات اللاعبين، ومن بعد صحح أي غلط فقسم «لاعبو فريقي».')),
        button('اختار البطاقات', Icons.add_photo_alternate, scan),
        if (busy) const Center(child: CircularProgressIndicator()),
      ],
      pitch(),
      [
        button('مسح الفريق كامل', Icons.delete_forever, () {
          squad.clear();
          save();
          say('تمسح الفريق');
        }),
      ],
    ];
    const tabs = [
      (Icons.dashboard, 'الرئيسية'),
      (Icons.style, 'لاعبو فريقي'),
      (Icons.document_scanner, 'الماسح'),
      (Icons.stadium, 'التشكيلة'),
      (Icons.settings, 'الإعدادات'),
    ];
    return Scaffold(
      appBar: AppBar(
        backgroundColor: bg,
        centerTitle: true,
        title: const Text.rich(
          TextSpan(text: 'PES', children: [TextSpan(text: 'taktik', style: TextStyle(color: gold))]),
          textDirection: TextDirection.ltr,
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 26),
        ),
      ),
      body: ListView(key: ValueKey(tab), padding: const EdgeInsets.all(16), children: pages[tab]),
      bottomNavigationBar: NavigationBar(
        backgroundColor: panel,
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: [for (final t in tabs) NavigationDestination(icon: Icon(t.$1), label: t.$2)],
      ),
    );
  }
}
