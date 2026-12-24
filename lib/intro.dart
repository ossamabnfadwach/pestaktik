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
  bool? accepted;
  bool checked = false;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      lang.value = p.getString('lang') ?? 'ar';
      setState(() => accepted = p.getBool('accepted') ?? false);
    });
  }

  Widget title(String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Text(t, style: const TextStyle(color: gold, fontSize: 20, fontWeight: FontWeight.bold)));

  @override
  Widget build(BuildContext context) {
    if (accepted == null) return const Scaffold();
    if (accepted!) return const Home();
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          Wrap(spacing: 8, children: [
            for (final (code, label) in const [('ar', 'العربية'), ('fr', 'Français'), ('en', 'English')])
              ChoiceChip(
                label: Text(label),
                selected: lang.value == code,
                onSelected: (_) async {
                  setState(() => lang.value = code);
                  (await SharedPreferences.getInstance()).setString('lang', code);
                },
              ),
          ]),
          title(tr('كيفاش تستعمل التطبيق', 'Comment utiliser l’application', 'How to use the app')),
          Text(tr(
              '1. دير سكرينشوت لبطاقة اللاعب: السمية، التقييم، المركز والقدرات باينين.\n2. دخل لـ "الماسح" واختار التصاور.\n3. راجع اللاعبين، وورك على أي لاعب باش تصححو.\n4. فالرئيسية ورك على "اختيار أفضل تشكيلة".',
              '1. Faites une capture de la carte : nom, note, poste et stats visibles.\n2. Ouvrez « Scanner » et choisissez les images.\n3. Vérifiez les joueurs ; touchez un joueur pour le corriger.\n4. Sur l’accueil, touchez « Meilleure équipe ».',
              '1. Screenshot the player card: name, rating, position and stats visible.\n2. Open "Scanner" and choose the images.\n3. Check your players; tap one to correct it.\n4. On Home, tap "Best lineup".')),
          title(tr('سياسة الخصوصية', 'Politique de confidentialité', 'Privacy policy')),
          Text(tr(
              '• التطبيق كيقرا غير التصاور اللي كتختار أنت.\n• قراءة النص كتم فالتيليفون، وما كنصيفطو تصاورك لحتى سيرفر ديالنا.\n• بيانات اللاعبين كتحفظ فالتيليفون، وتقدر تمسحها من الإعدادات.\n• مكتبة Google ML Kit تقدر تصيفط لـ Google معلومات تقنية على الأداء والاستعمال.\n• ما كاين لا حساب لا إشهارات.\n• التطبيق مستقل وما تابعش لـ Konami.',
              '• L’application lit uniquement les images que vous choisissez.\n• La lecture du texte se fait sur le téléphone ; vos images ne sont envoyées à aucun de nos serveurs.\n• Les données des joueurs restent sur le téléphone ; vous pouvez les supprimer dans les réglages.\n• Google ML Kit peut envoyer à Google des données techniques de performance et d’utilisation.\n• Pas de compte, pas de publicité.\n• Application indépendante, non affiliée à Konami.',
              '• The app reads only the images you choose.\n• Text is read on your phone; your images are not sent to any server of ours.\n• Player data stays on your phone; you can delete it in Settings.\n• Google ML Kit may send Google technical performance and usage data.\n• No account, no ads.\n• Independent app, not affiliated with Konami.')),
          CheckboxListTile(
            value: checked,
            onChanged: (v) => setState(() => checked = v!),
            title: Text(tr('قريت ووافقت', 'J’ai lu et j’accepte', 'I have read and agree')),
          ),
          FilledButton(
            onPressed: !checked
                ? null
                : () async {
                    (await SharedPreferences.getInstance()).setBool('accepted', true);
                    setState(() => accepted = true);
                  },
            child: Text(tr('متابعة', 'Continuer', 'Continue')),
          ),
          TextButton(
            onPressed: () => SystemNavigator.pop(),
            child: Text(tr('ما موافقش', 'Je refuse', 'I decline')),
          ),
        ]),
      ),
    );
  }
}
