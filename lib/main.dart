import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ui.dart';
import 'multi_card.dart';
import 'intro.dart';

const bg = Color(0xFF070E1F), panel = Color(0xFF111C36);
const gold = Color(0xFFD9B66F), blue = Color(0xFF3563F2);
const good = Color(0xFF3DDC84), warn = Color(0xFFFF9F43);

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
    home: const Gate(),
  ));
}

class Player {
  Player(this.name, this.position, this.rating,
      [this.image = '', List<String>? extra])
      : extra = extra ?? [];
  Map<String, int> stats = {};
  String name, position, image;
  int rating;
  List<String> extra; // مراكز أخرى يقدر يلعب فيها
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

// null = ما يمكنش يلعب تما
int? penalty(Player p, String slot) {
  if (p.position == slot) return 0;
  if (p.extra.contains(slot)) return 1;
  if (similar[slot]!.contains(p.position)) return 6;
  if (slot == 'GK' || p.position == 'GK') return null;
  const attack = ['CF', 'SS', 'LWF', 'RWF', 'AMF'];
  if (attack.contains(slot) && attack.contains(p.position)) return 10;
  return 30;
}

const statNames = [
  'Offensive Awareness', 'Ball Control', 'Dribbling', 'Tight Possession',
  'Low Pass', 'Lofted Pass', 'Finishing', 'Heading', 'Speed', 'Acceleration',
  'Kicking Power', 'Stamina', 'Physical Contact', 'Balance',
];

// القدرات المهمة فكل مركز
const keyStats = <String, List<String>>{
  'CB': ['Heading', 'Physical Contact', 'Speed'],
  'LB': ['Speed', 'Acceleration', 'Stamina', 'Lofted Pass'],
  'RB': ['Speed', 'Acceleration', 'Stamina', 'Lofted Pass'],
  'DMF': ['Physical Contact', 'Stamina', 'Low Pass'],
  'CMF': ['Low Pass', 'Lofted Pass', 'Stamina', 'Ball Control'],
  'AMF': ['Low Pass', 'Ball Control', 'Dribbling', 'Tight Possession'],
  'LMF': ['Speed', 'Stamina', 'Lofted Pass', 'Dribbling'],
  'RMF': ['Speed', 'Stamina', 'Lofted Pass', 'Dribbling'],
  'LWF': ['Speed', 'Acceleration', 'Dribbling', 'Tight Possession'],
  'RWF': ['Speed', 'Acceleration', 'Dribbling', 'Tight Possession'],
  'SS': ['Offensive Awareness', 'Finishing', 'Dribbling', 'Ball Control'],
  'CF': ['Offensive Awareness', 'Finishing', 'Kicking Power', 'Physical Contact'],
};

// قوة اللاعب فهاد المركز: نص التقييم ونص القدرات
double power(Player p, String slot) {
  final values = [
    for (final k in keyStats[slot] ?? const <String>[])
      if (p.stats[k] != null) p.stats[k]!
  ];
  if (values.isEmpty) return p.rating.toDouble();
  final avg = values.reduce((a, b) => a + b) / values.length;
  return (p.rating + avg) / 2;
}

Map<String, int> readStats(List<TextLine> lines) {
  final out = <String, int>{};
  for (final label in lines) {
    for (final name in statNames) {
      if (!label.text.toLowerCase().startsWith(name.toLowerCase())) continue;
      var value = int.tryParse(label.text.substring(name.length).trim());
      if (value == null) {
        var nearest = double.infinity;
        final box = label.boundingBox;
        for (final other in lines) {
          final n = int.tryParse(other.text.trim());
          final gap = other.boundingBox.left - box.right;
          if (n == null || gap < 0 || gap >= nearest) continue;
          if ((other.boundingBox.center.dy - box.center.dy).abs() > box.height * 0.6) continue;
          nearest = gap;
          value = n;
        }
      }
      if (value != null && value >= 30 && value <= 130) out[name] = value;
    }
  }
  return out;
}

// كيجرب جميع التوزيعات وكيختار أحسن واحد
(List<Player?>, int) lineup(String f, List<Player> squad) {
  final slots = formations[f]!;
  final groups = <String, List<Player>>{};
  for (final p in squad) {
    (groups[p.key] ??= []).add(p);
  }
  final dp = List<(int, List<Player?>)?>.filled(2048, null);
  dp[0] = (0, List<Player?>.filled(11, null));
  for (final versions in groups.values) {
    for (var mask = 2047; mask >= 0; mask--) {
      final cur = dp[mask];
      if (cur == null) continue;
      for (var i = 0; i < 11; i++) {
        if (mask & (1 << i) != 0) continue;
        for (final p in versions) {
          final cost = penalty(p, slots[i].$1);
          if (cost == null) continue;
          final next = mask | (1 << i);
          final total = cur.$1 +
              10000 + ((power(p, slots[i].$1) - cost) * 10).round();
          if (dp[next] == null || total > dp[next]!.$1) {
            dp[next] = (total, [...cur.$2]..[i] = p);
          }
        }
      }
    }
  }
  final top = dp.whereType<(int, List<Player?>)>()
      .reduce((a, b) => b.$1 > a.$1 ? b : a);
  return (top.$2, top.$1);
}

int strength(List<Player?> team) {
  final list = team.whereType<Player>().toList();
  if (list.isEmpty) return 0;
  return (list.fold(0, (s, p) => s + p.rating) / list.length).round();
}
Player? parse(List<TextLine> found, String image) {
  final lines = [...found];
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
    } else if (word.hasMatch(t) && !['Stats', 'FCB', 'FCE'].contains(t)) {
      name ??= t;
    }
  }
  if (name == null || position == null || rating == null) return null;
  return Player(name, position, rating, image)..stats = readStats(lines);
}

class PlayerCard extends StatelessWidget {
  const PlayerCard(this.slot, this.player, {super.key, this.height = 74});
  final String slot;
  final Player? player;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = player;
    const dark = TextStyle(color: bg, fontSize: 10, fontWeight: FontWeight.w900, height: 1.2);
    final fit = p == null ? null : penalty(p, slot);
    final edge = fit == null ? Colors.white38 : fit <= 1 ? good : fit <= 6 ? warn : Colors.redAccent;
    return SizedBox(
      width: height * 0.8,
      height: height,
      child: FittedBox(
        child: Container(
          width: 64,
          height: 80,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: p == null ? Colors.black38 : null,
            gradient: p == null
                ? null
                : LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: p.rating >= 90
                        ? const [Color(0xFFFFF0C2), gold]
                        : const [Color(0xFFB9D4FF), Color(0xFF5C8BFF)]),
            borderRadius: const BorderRadius.vertical(
                top: Radius.circular(8), bottom: Radius.circular(22)),
            border: Border.all(color: edge, width: 2),
          ),
          child: p == null
              ? Center(child: Text('+\n$slot', textAlign: TextAlign.center))
              : Column(children: [
                  Row(
                    textDirection: TextDirection.ltr,
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      Text('${p.rating}', style: dark.copyWith(fontSize: 14)),
                      Text(slot, style: dark),
                    ],
                  ),
                  Expanded(
                    child: ClipRect(
                      child: Transform.scale(
                        scale: 2.4,
                        alignment: const Alignment(-0.9, -0.9),
                        child: Image.file(File(p.image),
                            width: 64,
                            fit: BoxFit.cover,
                            alignment: Alignment.topLeft,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.person, color: bg, size: 30)),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 4),
                    child: Text(p.name.split(' ').last,
                        style: dark, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ]),
        ),
      ),
    );
  }
}

class Pitch extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final stripe = Paint();
    for (var i = 0; i < 10; i++) {
      stripe.color = i.isEven ? const Color(0xFF12573C) : const Color(0xFF156344);
      canvas.drawRect(Rect.fromLTWH(i * w / 10, 0, w / 10 + 1, h), stripe);
    }
    final line = Paint()
      ..color = Colors.white38
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(Rect.fromLTWH(4, 4, w - 8, h - 8), line);
    canvas.drawLine(Offset(w / 2, 4), Offset(w / 2, h - 4), line);
    canvas.drawCircle(Offset(w / 2, h / 2), h * 0.15, line);
    canvas.drawRect(Rect.fromLTWH(4, h * 0.22, w * 0.15, h * 0.56), line);
    canvas.drawRect(Rect.fromLTWH(w * 0.85 - 4, h * 0.22, w * 0.15, h * 0.56), line);
  }

  @override
  bool shouldRepaint(Pitch old) => false;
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

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((prefs) {
      lang.value = prefs.getString('lang') ?? 'ar';
      setState(() {
        squad = (prefs.getStringList('squad') ?? []).map((s) {
          final v = s.split('|');
          final player = Player(v[0], v[1], int.parse(v[2]), v.length > 3 ? v[3] : '',
              v.length > 4 && v[4].isNotEmpty ? v[4].split(',') : null);
          if (v.length > 5 && v[5].isNotEmpty) {
            player.stats = {
              for (final e in v[5].split(';')) e.split(':')[0]: int.parse(e.split(':')[1])
            };
          }
          return player;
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
    await prefs.setStringList(
        'squad',
        squad
            .map((p) =>
                '${p.name}|${p.position}|${p.rating}|${p.image}|${p.extra.join(',')}|${p.stats.entries.map((e) => '${e.key}:${e.value}').join(';')}')
            .toList());
  }

  Future<void> scan() async {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    final images = await ImagePicker().pickMultiImage();
    await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    if (images.isEmpty) return;
    setState(() => busy = true);
    final reader = TextRecognizer(script: TextRecognitionScript.latin);
    var added = 0, failed = 0;
    for (final img in images) {
      final r = await reader.processImage(InputImage.fromFilePath(img.path));
            for (final (card, file) in await cropCards(r, img.path)) {
final p = parse(card, file);
      if (p == null) {
        failed++;
      } else {
        final old = squad.where((s) => s.key == p.key && s.rating == p.rating);
        if (old.isEmpty) {
          squad.add(p);
          added++;
        } else {
          // إعادة المسح كتحدث القدرات والتصويرة
          old.first.stats = p.stats;
          old.first.image = p.image;
        }
      }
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
    final extra = <String>{...?p?.extra};
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, update) => AlertDialog(
          scrollable: true,
          content: SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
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
              Text(
                  tr('القدرات المقروءة: ${p?.stats.length ?? 0}/14',
                      'Stats lues : ${p?.stats.length ?? 0}/14',
                      'Stats read: ${p?.stats.length ?? 0}/14')),
              Text(tr('مراكز أخرى يقدر يلعب فيها', 'Autres postes possibles', 'Other positions')),
              Wrap(spacing: 4, children: [
                for (final k in similar.keys.where((k) => k != pos))
                  FilterChip(
                    label: Text(k),
                    selected: extra.contains(k),
                    onSelected: (on) => update(() => on ? extra.add(k) : extra.remove(k)),
                  ),
              ]),
            ]),
          ),
          actions: [
            if (p != null)
              TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: Text(tr('مسح اللاعب', 'Supprimer', 'Delete'),
                      style: const TextStyle(color: warn))),
            FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: Text(tr('حفظ', 'Enregistrer', 'Save'))),
          ],
        ),
      ),
    );
    if (ok == false && p != null) {
      squad.remove(p);
      await save();
      return;
    }
    final n = int.tryParse(rating.text);
    final clean = name.text.trim().replaceAll('|', '');
    if (ok != true || n == null || clean.isEmpty) return;
    extra.remove(pos);
    if (p == null) {
      squad.add(Player(clean, pos, n, '', extra.toList()));
    } else {
      p.name = clean;
      p.position = pos;
      p.rating = n;
      p.extra = extra.toList();
    }
    await save();
  }

  Widget button(String text, IconData icon, VoidCallback tap) => Padding(
        padding: const EdgeInsets.all(8),
        child: FilledButton.icon(
          style: FilledButton.styleFrom(
              backgroundColor: blue,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(50),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
          onPressed: tap,
          icon: Icon(icon),
          label: Text(text),
        ),
      );

  Widget stat(String label, String value) => Expanded(
        child: Container(
          margin: const EdgeInsets.all(8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: panel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: gold.withOpacity(0.4))),
          child: Column(children: [
            Text(value,
                textDirection: TextDirection.ltr,
                style: const TextStyle(fontSize: 26, color: gold, fontWeight: FontWeight.w900)),
            Text(label),
          ]),
        ),
      );

  Widget grid(List<Player> players) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final p in players)
          GestureDetector(onTap: () => edit(p), child: PlayerCard(p.position, p)),
      ]);

  Widget page(List<Widget> children) =>
      ListView(key: ValueKey(tab), padding: const EdgeInsets.all(12), children: children);

  Widget pitch(Map<String, (List<Player?>, int)> all, String best) {
    final formation = chosen ?? best;
    final team = all[formation]!.$1;
    return Row(children: [
      Container(
        width: 150,
        color: panel.withOpacity(0.5),
        child: ListView(padding: const EdgeInsets.all(8), children: [
          Text('${tr('قوة الفريق', 'Force', 'Strength')}: ${strength(team)}',
              style: const TextStyle(color: gold, fontSize: 16, fontWeight: FontWeight.bold)),
          Wrap(spacing: 4, children: [
            for (final f in [null, ...formations.keys])
              ChoiceChip(
                label: Text(
                    f == null ? tr('تلقائي', 'Auto', 'Auto') : f == best ? '★ $f' : f,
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
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(14)),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: LayoutBuilder(
              builder: (_, box) => CustomPaint(
                painter: Pitch(),
                child: Stack(fit: StackFit.expand, children: [
                  for (final (i, s) in formations[formation]!.indexed)
                    Align(
          alignment: Alignment(-s.$3, s.$2),
                      child: GestureDetector(
                        onTap: team[i] == null ? null : () => edit(team[i]),
                        child: PlayerCard(s.$1, team[i],
                            height: (box.maxHeight * 0.22).clamp(50.0, 90.0)),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final all = {for (final f in formations.keys) f: lineup(f, squad)};
    final best = all.keys.reduce((a, b) => all[b]!.$2 > all[a]!.$2 ? b : a);
    final team = all[chosen ?? best]!.$1;
    final body = switch (tab) {
      0 => page([
          const Center(
              child: Text('PEStaktik',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 36, color: gold, fontWeight: FontWeight.w900))),
          Row(children: [
            stat(tr('اللاعبين', 'Joueurs', 'Players'), '${squad.length}'),
            stat(tr('التشكيلة', 'Équipe', 'Lineup'), '${team.whereType<Player>().length}/11'),
            stat(tr('القوة', 'Force', 'Strength'), '${strength(team)}'),
          ]),
          button(tr('ماسح البطاقات', 'Scanner de cartes', 'Card scanner'),
              Icons.document_scanner, () => setState(() => tab = 2)),
          button(tr('ابنِ تشكيلتك', 'Créer ta formation', 'Build your lineup'),
              Icons.stadium, () => setState(() => tab = 3)),
        ]),
      1 => page([
          button(tr('زيد لاعب بيدك', 'Ajouter un joueur', 'Add a player'),
              Icons.person_add, () => edit()),
          Text(tr('ضغط على اللاعب باش تعدلو أو تمسحو',
              'Touchez un joueur pour le modifier ou le supprimer',
              'Tap a player to edit or delete')),
          const SizedBox(height: 8),
          grid(squad),
        ]),
      2 => page([
          button(tr('اختار البطاقات', 'Choisir les cartes', 'Choose cards'),
              Icons.add_photo_alternate, scan),
          if (busy) const Center(child: CircularProgressIndicator()),
        ]),
      3 => pitch(all, best),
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
              Icons.delete_forever, () async {
            final yes = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                content: Text(tr('واش متأكد؟', 'Vous êtes sûr ?', 'Are you sure?')),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: Text(tr('لا', 'Non', 'No'))),
                  TextButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(tr('آه', 'Oui', 'Yes'))),
                ],
              ),
            );
            if (yes == true) {
              squad.clear();
              await save();
            }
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
          return ProShell(tab: tab, onTab: (i) => setState(() => tab = i),
        body: body, squad: squad, team: team, formation: chosen ?? best,
        onFormation: (f) => setState(() => chosen = f),
        onScan: scan, onEdit: edit);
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
                      Text(t.$2,
                          style: TextStyle(
                              fontSize: 10, color: tab == i ? gold : Colors.white54)),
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
