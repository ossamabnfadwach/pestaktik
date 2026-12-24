import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'main.dart';

class Gate extends StatefulWidget {
  const Gate({super.key});
  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  SharedPreferences? prefs;
  int step = 0;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      lang.value = p.getString('lang') ?? 'ar';
      setState(() => prefs = p);
    });
  }

  void mark(String key) async {
    await prefs!.setBool(key, true);
    setState(() {});
  }

  Widget screen(List<Widget> children) => Scaffold(
      body: SafeArea(
          child: Center(
              child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(children: children)))));

  Widget privacy() => screen([
        Wrap(spacing: 8, children: [
          for (final (code, label) in const [('ar', 'العربية'), ('fr', 'Français'), ('en', 'English')])
            ChoiceChip(
              label: Text(label),
              selected: lang.value == code,
              onSelected: (_) {
                setState(() => lang.value = code);
                prefs!.setString('lang', code);
              },
            ),
        ]),
        const SizedBox(height: 12),
        Text(tr('سياسة الخصوصية', 'Politique de confidentialité', 'Privacy policy'),
            style: const TextStyle(color: gold, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Text(tr(
            '• التطبيق كيقرا غير التصاور اللي كتختار أنت.\n• قراءة النص كتم فالتيليفون، وما كنصيفطو تصاورك لحتى سيرفر ديالنا.\n• بيانات اللاعبين كتحفظ فالتيليفون، وتقدر تمسحها من الإعدادات.\n• مكتبة Google ML Kit تقدر تصيفط لـ Google معلومات تقنية على الأداء والاستعمال.\n• ما كاين لا حساب لا إشهارات.\n• التطبيق مستقل وما تابعش لـ Konami.',
            '• L’application lit uniquement les images que vous choisissez.\n• La lecture du texte se fait sur le téléphone ; vos images ne sont envoyées à aucun de nos serveurs.\n• Les données des joueurs restent sur le téléphone ; vous pouvez les supprimer dans les réglages.\n• Google ML Kit peut envoyer à Google des données techniques de performance et d’utilisation.\n• Pas de compte, pas de publicité.\n• Application indépendante, non affiliée à Konami.',
            '• The app reads only the images you choose.\n• Text is read on your phone; your images are not sent to any server of ours.\n• Player data stays on your phone; you can delete it in Settings.\n• Google ML Kit may send Google technical performance and usage data.\n• No account, no ads.\n• Independent app, not affiliated with Konami.')),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: () => mark('accepted'),
            child: Text(tr('موافق', 'J’accepte', 'I agree'))),
        TextButton(
            onPressed: () => SystemNavigator.pop(),
            child: Text(tr('ما موافقش', 'Je refuse', 'I decline'))),
      ]);

  Widget tutorial() {
    final steps = [
      (Icons.screenshot, tr('دير سكرينشوت لبطاقة اللاعب: السمية، التقييم، المركز والقدرات باينين.', 'Faites une capture de la carte : nom, note, poste et stats visibles.', 'Screenshot the player card: name, rating, position and stats visible.')),
      (Icons.document_scanner, tr('دخل لـ "الماسح" واختار التصاور.', 'Ouvrez « Scanner » et choisissez les images.', 'Open "Scanner" and choose the images.')),
      (Icons.edit, tr('فـ "لاعبي" ورك على أي لاعب باش تصححو.', 'Dans « Joueurs », touchez un joueur pour le corriger.', 'In "Players", tap a player to correct it.')),
      (Icons.auto_fix_high, tr('فالرئيسية ورك على "اختيار أفضل تشكيلة".', 'Sur l’accueil, touchez « Meilleure équipe ».', 'On Home, tap "Best lineup".')),
    ];
    final last = step == steps.length - 1;
    return screen([
      Icon(steps[step].$1, size: 80, color: gold),
      const SizedBox(height: 16),
      Text(steps[step].$2, textAlign: TextAlign.center, style: const TextStyle(fontSize: 20)),
      const SizedBox(height: 12),
      Text('${step + 1} / ${steps.length}', textDirection: TextDirection.ltr),
      const SizedBox(height: 12),
      FilledButton(
          onPressed: () => last ? mark('tutorialDone') : setState(() => step++),
          child: Text(last ? tr('يلاه نبداو', 'C’est parti', 'Let’s start') : tr('التالي', 'Suivant', 'Next'))),
      if (!last)
        TextButton(
            onPressed: () => mark('tutorialDone'),
            child: Text(tr('تخطي', 'Passer', 'Skip'))),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    if (prefs == null) return const Scaffold();
    if (!(prefs!.getBool('accepted') ?? false)) return privacy();
    if (!(prefs!.getBool('tutorialDone') ?? false)) return tutorial();
    return const Home();
  }
}
