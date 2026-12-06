import 'package:flutter/material.dart';

import 'package:neuroscan/store.dart';

import 'ryma_texts.dart';
import 'ryma_texts_richa.dart';

/// RYMA'S PART — French / English / Arabic for every Pinky Promise screen.
/// One shared notifier: tapping a language pill re-translates everything at once,
/// and Arabic flips the layout right-to-left.
enum RymaLang { fr, en, ar }

final rymaLang = ValueNotifier<RymaLang>(_initialLang());

/// Start in the patient's own language when Fulla knows it ("Arabe tunisien" by default), else French.
RymaLang _initialLang() {
  final saved = FullaStore.instance.current?.language.toLowerCase() ?? '';
  if (saved.contains('arab')) return RymaLang.ar;
  if (saved.contains('angl') || saved.contains('engl')) return RymaLang.en;
  return RymaLang.fr;
}

/// Every text of the part, in the 3 languages (fr, en, ar).
const _texts = <String, (String, String, String)>{
  'planet': ('Planète Pinky Promise', 'Pinky Promise Planet', 'كوكب وعد الخنصر'),
  'planetSub': ('Ryma · ma promesse', 'Ryma · my promise', 'ريما · وعدي'),
  'homeSize': ('taille accueil', 'home-screen size', 'حجم الشاشة الرئيسية'),
  'language': ('Langue', 'Language', 'اللغة'),
  'land': ('Touche la planète pour atterrir', 'Tap the planet to land', 'المسي الكوكب للهبوط'),
  'garden': ('Jardin Pinky Promise', 'Pinky Promise Garden', 'حديقة وعد الخنصر'),
  'back': ('Retour', 'Back', 'رجوع'),
  'music': ('Berceuse', 'Lullaby', 'تهويدة'),
  // Richa's welcome
  'q1': ('Coucou ! Je suis Richa, la fée de ton jardin ✨', 'Hi! I’m Richa, your garden fairy ✨', 'مرحبًا! أنا ريشة، جنّية حديقتك ✨'),
  'q2': ('Chaque mois, un petit auto-examen fait fleurir ta fleur 🌸', 'Every month, a little self-check makes your flower bloom 🌸',
      'كل شهر، فحص ذاتي صغير يجعل زهرتكِ تتفتّح 🌸'),
  'q3': ('Tes amies font fleurir les leurs. Gardons notre flamme ensemble 🔥', 'Your friends grow theirs too. Let’s keep our flame together 🔥',
      'صديقاتكِ يُزهرن أزهارهنّ أيضًا. لنحافظ على شعلتنا معًا 🔥'),
  'q4': ('Touche une lanterne pour explorer. Une berceuse ? La note de musique 🎵', 'Tap a lantern to explore. A lullaby? The music note 🎵',
      'المسي فانوسًا لتستكشفي. تهويدة؟ النوتة الموسيقية 🎵'),
  'q5': ('Et souviens-toi : c’est toujours ton médecin qui décide 💗', 'And remember: your doctor always decides 💗',
      'وتذكّري: طبيبك هو من يقرّر دائمًا 💗'),
  'tapMe': ('touche-moi pour continuer', 'tap me to continue', 'المسيني للمتابعة'),
  'soon': ('Ce coin du jardin fleurit bientôt 🌸', 'This corner of the garden blooms soon 🌸', 'هذا الركن من الحديقة سيزهر قريبًا 🌸'),
  // lanterns (the corners of the garden — Stage 6)
  'spotPromise': ('Ma promesse', 'My promise', 'وعدي'),
  'spotMammo': ('Ma mammographie', 'My mammogram', 'الماموغرام'),
  'spotResult': ('Mon résultat', 'My result', 'نتيجتي'),
  'spotCourt': ('Tribunal du jardin', 'Garden Court', 'محكمة الحديقة'),
  'spotGates': ('Les six portes', 'The six gates', 'الأبواب الستّة'),
};

/// Makes the current language visible to every widget below it, so that even `const`
/// widgets re-translate when the language changes; Arabic flips the layout right-to-left.
class RymaLocalized extends StatelessWidget {
  const RymaLocalized({super.key, required this.builder});
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return _LangScope(
      child: ValueListenableBuilder<RymaLang>(
        valueListenable: rymaLang,
        builder: (context, lang, _) => Directionality(
          textDirection: lang == RymaLang.ar ? TextDirection.rtl : TextDirection.ltr,
          child: Builder(builder: builder),
        ),
      ),
    );
  }
}

class _LangScope extends InheritedNotifier<ValueNotifier<RymaLang>> {
  _LangScope({required super.child}) : super(notifier: rymaLang);
}

extension RymaTr on BuildContext {
  /// Translation of [key] in the current language (and rebuilds this widget when it changes).
  String tr(String key) {
    final lang = dependOnInheritedWidgetOfExactType<_LangScope>()?.notifier?.value ?? rymaLang.value;
    final t = _texts[key] ?? stage6Texts[key] ?? richaTexts[key];
    if (t == null) return key;
    return switch (lang) { RymaLang.fr => t.$1, RymaLang.en => t.$2, RymaLang.ar => t.$3 };
  }
}

/// The 3 glossy pills: FR · EN · عربي.
class LangSwitcher extends StatelessWidget {
  const LangSwitcher({super.key, this.dark = false});

  /// true on a light background (the garden): frosted white pill, plum text.
  final bool dark;

  static const _labels = {RymaLang.fr: 'FR', RymaLang.en: 'EN', RymaLang.ar: 'عربي'};

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<RymaLang>(
      valueListenable: rymaLang,
      builder: (context, lang, _) => Semantics(
        label: context.tr('language'),
        child: Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: dark ? 0.55 : 0.14),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.9 : 0.25)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final l in RymaLang.values)
              GestureDetector(
                onTap: () => rymaLang.value = l,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    gradient: l == lang ? const LinearGradient(colors: [Color(0xFFFF8FC2), Color(0xFFC9B8FF)]) : null,
                    boxShadow: l == lang ? [BoxShadow(color: const Color(0xFFFF8FC2).withValues(alpha: 0.6), blurRadius: 12)] : null,
                  ),
                  child: Text(_labels[l]!,
                      style: TextStyle(
                          color: l == lang ? Colors.white : (dark ? const Color(0xFF34203F) : const Color(0xFFF3DCEB)),
                          fontWeight: FontWeight.w800,
                          fontSize: 14)),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
