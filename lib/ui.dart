import 'dart:io';
import 'package:flutter/material.dart';
import 'main.dart';

const navy = Color(0xFF0A1740), neon = Color(0xFF2E8BFF);

BoxDecoration box([Color edge = neon, Color fill = navy]) => BoxDecoration(
    color: fill,
    borderRadius: BorderRadius.circular(10),
    border: Border.all(color: edge, width: 1.5));

class ProCard extends StatelessWidget {
  const ProCard(this.slot, this.p, this.height, {super.key});
  final String slot;
  final Player? p;
  final double height;

  @override
  Widget build(BuildContext context) {
    final pl = p;
    final fit = pl == null ? null : penalty(pl, slot);
    final edge = fit == null ? Colors.white38 : fit <= 1 ? neon : fit <= 6 ? warn : Colors.redAccent;
    const white = TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w900);
    return SizedBox(
      height: height,
      width: height * 0.85,
      child: FittedBox(
        child: Container(
          width: 68,
          height: 80,
          clipBehavior: Clip.antiAlias,
          decoration: box(edge),
          child: pl == null
              ? Center(child: Text('+ $slot', style: white))
              : Stack(textDirection: TextDirection.ltr, children: [
                  Positioned(
                    right: 0, top: 0, width: 46, height: 63,
                    child: ClipRect(
                      child: Transform.scale(
                        scale: 2.4,
                        alignment: const Alignment(-0.9, -0.9),
                        child: Image.file(File(pl.image),
                            fit: BoxFit.cover,
                            alignment: Alignment.topLeft,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.person, color: Colors.white38, size: 20)),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 3, top: 3,
                    child: Column(children: [
                      Text(slot, style: white),
                      Text('${pl.rating}', style: white.copyWith(fontSize: 17)),
                    ]),
                  ),
                  Positioned(
                    left: 0, right: 0, bottom: 0,
                    child: Container(
                      color: Colors.black87,
                      child: Text(pl.name.split(' ').last,
                          style: white, textAlign: TextAlign.center,
                          maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }
}

class ProShell extends StatelessWidget {
  const ProShell({super.key, required this.tab, required this.onTab, required this.body,
      required this.squad, required this.team, required this.formation,
      required this.onFormation, required this.onScan, required this.onEdit});
  final int tab;
  final ValueChanged<int> onTab;
  final Widget body;
  final List<Player> squad;
  final List<Player?> team;
  final String formation;
  final ValueChanged<String?> onFormation;
  final VoidCallback onScan;
  final ValueChanged<Player> onEdit;

  Widget item(int i, IconData icon, String text) => Expanded(
        child: GestureDetector(
          onTap: () => onTab(i),
          child: Container(
            margin: const EdgeInsets.all(3),
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: box(neon, tab == i ? blue : navy),
            child: Row(children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Expanded(child: Text(text, style: const TextStyle(fontSize: 12))),
            ]),
          ),
        ),
      );

  Widget field() {
    final total = team.fold(0, (s, p) => s + (p?.rating ?? 0));
    return Column(children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        DropdownButton<String>(
          value: formation,
          items: [for (final f in formations.keys) DropdownMenuItem(value: f, child: Text(f))],
          onChanged: onFormation,
        ),
        Text('${tr('القوة الإجمالية', 'Force totale', 'Total')}: $total',
            style: const TextStyle(color: gold, fontWeight: FontWeight.w900)),
        FilledButton.icon(
          style: FilledButton.styleFrom(backgroundColor: blue, foregroundColor: Colors.white),
          onPressed: () => onFormation(null),
          icon: const Icon(Icons.auto_fix_high, size: 16),
          label: Text(tr('اختيار أفضل تشكيلة', 'Meilleure équipe', 'Best lineup')),
        ),
      ]),
      Expanded(
        child: LayoutBuilder(
          builder: (_, size) => Stack(fit: StackFit.expand, children: [
              // التيران مقلوب باش المرمى يكون لتحت
              RotatedBox(quarterTurns: 1, child: CustomPaint(painter: Pitch())),
              for (final (i, s) in formations[formation]!.indexed)
                Align(
                  // الحارس لتحت والهجوم لفوق
                  alignment: Alignment(s.$2, s.$3),
                  child: GestureDetector(
                    onTap: team[i] == null ? null : () => onEdit(team[i]!),
                    child: ProCard(s.$1, team[i], (size.maxHeight * 0.23).clamp(40.0, 90.0)),
                  ),
                ),
            ]),
        ),
      ),
    ]);
  }

  Widget players() => Container(
        width: 140,
        padding: const EdgeInsets.all(6),
        decoration: box(),
        child: Column(children: [
          Text('${tr('لاعبي', 'Mes joueurs', 'My players')} (${squad.length})'),
          Expanded(
            child: SingleChildScrollView(
              child: Wrap(spacing: 4, runSpacing: 4, children: [
                for (final p in squad.where((p) => !team.contains(p)))
                  GestureDetector(
                      onTap: () => onEdit(p), child: ProCard(p.position, p, 70)),
              ]),
            ),
          ),
          FilledButton(
              onPressed: onScan,
              child: Text(tr('+ إضافة لاعبين', '+ Ajouter', '+ Add'))),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final home = tab == 0 || tab == 3;
    return Scaffold(
      body: SafeArea(
        child: Row(textDirection: TextDirection.ltr, children: [
          Container(
            width: 120,
            padding: const EdgeInsets.all(4),
            child: Column(children: [
              const Text('ProTaktik',
                  textDirection: TextDirection.ltr,
                  style: TextStyle(fontSize: 22, color: neon, fontWeight: FontWeight.w900)),
              const Text('Build Your Best XI', style: TextStyle(fontSize: 9)),
              item(0, Icons.home, tr('الرئيسية', 'Accueil', 'Home')),
              item(1, Icons.people, tr('لاعبي', 'Joueurs', 'Players')),
              item(2, Icons.document_scanner, tr('الماسح', 'Scanner', 'Scanner')),
              item(4, Icons.settings, tr('الإعدادات', 'Réglages', 'Settings')),
            ]),
          ),
          Expanded(child: home ? field() : body),
          if (home) players(),
        ]),
      ),
    );
  }
}
