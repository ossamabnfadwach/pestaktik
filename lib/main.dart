import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';

const bg = Color(0xFF070E1F), panel = Color(0xFF111C36);
const gold = Color(0xFFD9B66F), blue = Color(0xFF3563F2);

final lang = ValueNotifier<String>('ar');
String tr(String ar, String fr, String en) =>
    lang.value == 'fr' ? fr : lang.value == 'en' ? en : ar;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations(
      [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bg,
      colorScheme: const ColorScheme.dark(primary: gold, surface: panel),
    ),
    builder: (c, child) => ValueListenableBuilder<String>(
      valueListenable: lang,
      builder: (_, l, __) => Directionality(
          textDirection: l == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: child!),
    ),
    home: const Home(),
  ));
}

class Player {
  Player(this.name, this.position, this.rating, [this.image = '']);
  String name, position, image;
  int rating;
  String get key => name.toLowerCase().replaceAll('é', 'e');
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
    if (team[i] == null && !used.contains(p.key)) {
      team[i] = p;
      used.add(p.key);
      total += 1000 + score;
    }
  }
  return (team, total);
}

Player? parse(RecognizedText result, String image) {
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
  return Player(name, position, rating, image);
}

class PlayerCard extends StatelessWidget {
  const PlayerCard(this.position, this.player, {super.key});
  final String position;
  final Player? player;

  @override
  Widget build(BuildContext context) {
    final p = player;
    const dark = TextStyle(color: bg, fontSize: 9, fontWeight: FontWeight.bold);
    return Container(
      width: 56,
      height: 68,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: p == null ? Colors.black45 : null,
        gradient: p == null
            ? null
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: p.rating >= 90
                    ? const [Color(0xFFFFE7A8), gold]
                    : const [Color(0xFF9CC4FF), blue]),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: Colors.white38),
      ),
      child: p == null
          ? Center(child: Text('+\n$position', textAlign: TextAlign.center))
          : Column(children: [
              Text('${p.rating} ${p.position}', style: dark, textDirection: TextDirection.ltr),
              Expanded(
                child: ClipRect(
                  child: Transform.scale(
                    scale: 2.4,
                    alignment: const Alignment(-0.9, -0.9),
                    child: Image.file(File(p.image),
                        width: 56,
                        fit: BoxFit.cover,
                        alignment: Alignment.topLeft,
                        errorBuilder: (_, __, ___) =>
                            const Icon(Icons.person, color: bg, size: 16)),
                  ),
                ),
              ),
              Text(p.name.split(' ').last, style: dark, maxLines: 1, overflow: TextOverflow.ellipsis),
            ]),
    );
  }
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

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      lang.value = prefs.getString('lang') ?? 'ar';
      setState(() {
        squad = (prefs.getStringList('squad') ?? []).map((s) {
          final v = s.split('|');
          return Player(v[0], v[1], int.parse(v[2]), v.length > 3 ? v[3] : '');
        }).toList();
      });
    });
  }

  Future<void> setLang(String code) async {
    lang.value = code;
    setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', code);
  }

  Future<void> save() async {
    squad.sort((a, b) => b.rating.compareTo(a.rating));
    setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('squad',
        squad.map((p) => '${p.name}|${p.position}|${p.rating}|${p.image}').toList());
  }

  Future<void> scan() async {
    final images = await ImagePicker().pickMultiImage();
    if (images.isEmpty) return;
    setState(() => busy = true);
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    var added = 0, failed = 0;
    for (final img in images) {
      final r = await reader.processImage(InputImage.fromFilePath(img.path));
      final p = parse(r, img.path);
      if (p == null) {
        failed++;
      } else if (!squad.any((s) => s.key == p.key && s.rating == p.rating)) {
        squad.add(p);
        added++;
      }
    }
    await reader.close();
    busy = false;
    await save();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(tr('تزادو $added، ما تقراوش $failed',
              'Ajoutés : $added, non lus : $failed',
              'Added: $added, not read: $failed'))));
    }
  }

  Future<void> edit([Player? p]) async {
    final name = TextEditingController(text: p?.name);
    final rating = TextEditingController(text: p?.rating.toString());
    var pos = p?.position ?? 'CF';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          scrollable: true,
          content: Column(children: [
            TextField(controller: name,
                decoration: InputDecoration(labelText: tr('السمية', 'Nom', 'Name'))),
            TextField(controller: rating, keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: tr('التقييم', 'Note', 'Rating'))),
            DropdownButton<String>(
              value: pos,
              isExpanded: true,
              items: [for (final k in similar.keys) DropdownMenuItem(value: k, child: Text(k))],
              onChanged: (v) => update(() => pos = v!),
            ),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('حفظ', 'Enregistrer', 'Save'))),
          ],
        ),
      ),
    );
    final n = int.tryParse(rating.text);
    final clean = name.text.trim().replaceAll('|', '');
    if (ok != true || n == null || clean.isEmpty) return;
    if (p == null) {
      squad.add(Player(clean, pos, n));
    } else {
      p.name = clean;
      p.position = pos;
      p.rating = n;
    }
    await save();
  }

  Widget button(String text, IconData icon, VoidCallback tap) => Padding(
        padding: const EdgeInsets.all(8),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48)),
          onPressed: tap,
          icon: Icon(icon),
          label: Text(text),
        ),
      );

  Widget grid(List<Player> players) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in players)
          GestureDetector(
            onTap: () => edit(p),
            onLongPress: () {
              squad.remove(p);
              save();
            },
            child: PlayerCard(p.position, p),
          ),
      ]);

  Widget page(List<Widget> children) =>
      ListView(key: ValueKey(tab), padding: const EdgeInsets.all(12), children: children);

  Widget pitch() {
    final team = lineup(formation, squad).$1;
    return Row(children: [
      SizedBox(
        width: 140,
        child: ListView(padding: const EdgeInsets.all(8), children: [
          Wrap(spacing: 4, children: [
            for (final f in [null, ...formations.keys])
              ChoiceChip(
                label: Text(f ?? tr('تلقائي', 'Auto', 'Auto'),
                    textDirection: f == null ? null : TextDirection.ltr),
                selected: chosen == f,
                onSelected: (_) => setState(() => chosen = f),
              ),
          ]),
          Text(tr('الاحتياط', 'Remplaçants', 'Substitutes'),
              style: const TextStyle(color: gold)),
          const SizedBox(height: 6),
          grid(squad.where((p) => !team.contains(p)).toList()),
        ]),
      ),
      Expanded(
        child: Container(
          margin: const EdgeInsets.all(6),
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF0E3A2F), Color(0xFF1B5E45)]),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white38, width: 2)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Stack(children: [
              const Center(child: VerticalDivider(color: Colors.white30)),
              Center(
                child: Container(
                  width: 90,
                  height: 90,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle, border: Border.all(color: Colors.white30)),
                ),
              ),
              for (final (i, s) in formations[formation]!.indexed)
                Align(
                  alignment: Alignment(-s.$3, s.$2),
                  child: GestureDetector(
                    onTap: team[i] == null ? null : () => edit(team[i]),
                    child: PlayerCard(s.$1, team[i]),
                  ),
                ),
            ]),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final filled = lineup(formation, squad).$1.whereType<Player>().length;
    final body = switch (tab) {
      0 => page([
          const Center(
              child: Text('PEStaktik',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 36, color: gold, fontWeight: FontWeight.bold))),
          Center(
              child: Text(tr(
                  'اللاعبين: ${squad.length}  •  جاهزية الفريق: $filled/11',
                  'Joueurs : ${squad.length}  •  Équipe prête : $filled/11',
                  'Players: ${squad.length}  •  Team ready: $filled/11'))),
          button(tr('ماسح البطاقات', 'Scanner de cartes', 'Card scanner'),
              Icons.document_scanner, () => setState(() => tab = 2)),
          button(tr('ابنِ تشكيلتك', 'Créer ta formation', 'Build your lineup'),
              Icons.stadium, () => setState(() => tab = 3)),
        ]),
      1 => page([
          button(tr('زيد لاعب بيدك', 'Ajouter un joueur', 'Add a player'),
              Icons.person_add, () => edit()),
          Text(tr('ضغطة: تعديل  •  ضغطة طويلة: مسح',
              'Appui : modifier  •  Appui long : supprimer',
              'Tap: edit  •  Long press: delete')),
          const SizedBox(height: 8),
          grid(squad),
        ]),
      2 => page([
          button(tr('اختار البطاقات', 'Choisir les cartes', 'Choose cards'),
              Icons.add_photo_alternate, scan),
          if (busy) const Center(child: CircularProgressIndicator()),
        ]),
      3 => pitch(),
      _ => page([
          Text(tr('اللغة', 'Langue', 'Language'),
              style: const TextStyle(color: gold, fontSize: 18)),
          Wrap(spacing: 8, children: [
            for (final (code, label) in const [
              ('ar', 'العربية'),
              ('fr', 'Français'),
              ('en', 'English'),
            ])
              ChoiceChip(
                label: Text(label),
                selected: lang.value == code,
                onSelected: (_) => setLang(code),
              ),
          ]),
          const SizedBox(height: 12),
          button(tr('مسح الفريق كامل', 'Supprimer toute l’équipe', 'Delete the whole team'),
              Icons.delete_forever, () {
            squad.clear();
            save();
          }),
        ]),
    };
    final tabs = [
      (Icons.dashboard, tr('الرئيسية', 'Accueil', 'Home')),
      (Icons.style, tr('فريقي', 'Équipe', 'My team')),
      (Icons.document_scanner, tr('الماسح', 'Scanner', 'Scanner')),
      (Icons.stadium, tr('التشكيلة', 'Formation', 'Lineup')),
      (Icons.settings, tr('الإعدادات', 'Réglages', 'Settings')),
    ];
    return Scaffold(
      body: SafeArea(
        child: Row(children: [
          Container(
            width: 72,
            color: panel,
            child: Column(children: [
              for (final (i, t) in tabs.indexed)
                Expanded(
                  child: InkWell(
                    onTap: () => setState(() => tab = i),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(t.$1, color: tab == i ? gold : Colors.white54),
                      Text(t.$2, style: TextStyle(fontSize: 10, color: tab == i ? gold : Colors.white54)),
                    ]),
                  ),
                ),
            ]),
          ),
          Expanded(child: body),
        ]),
      ),
    );
  }
}
