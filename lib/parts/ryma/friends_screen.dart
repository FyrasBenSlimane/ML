import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'garden_visit_screen.dart';
import 'ryma_i18n.dart';
import 'ryma_music.dart';
import 'ryma_social.dart';
import 'ryma_state.dart';
import 'ryma_ui.dart';
import 'ryma_widgets.dart';

/// RYMA'S PART — « Mes amies »: the friends' garden. Each friend = a generated alias + avatar, her 🔥 and our shared 🔥
/// (months in a row we BOTH did our self-check), sorted by that shared flame. Tap to visit her garden; add a friend
/// with her code. Never a real name, never a face, never a health detail.
class FriendsScreen extends StatelessWidget {
  const FriendsScreen({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    return PinkyPage(
      titleKey: 'spotFriends',
      embedded: embedded,
      builder: (context) => ListenableBuilder(
        listenable: PinkyPromiseStore.instance,
        builder: (context, _) {
          final s = PinkyPromiseStore.instance;
          final friends = [...s.friends]..sort((a, b) => s.togetherStreak(b).compareTo(s.togetherStreak(a)));
          final total = s.friends.length + 1;
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            RichaSays(text: context.tr('friendsIntro'), voice: 'friendsIntro'),
            // this month's goal for the whole garden
            GlassCard(
              gradient: RymaColors.hero,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(context.tr('gardenGoal'), style: RymaText.headline)),
                  StatusPill('${s.bloomedThisMonth}/$total', color: RymaColors.mint, icon: Icons.local_florist_rounded),
                ]),
                const SizedBox(height: 4),
                Text(context.tr('circleHint'), style: RymaText.caption),
                const SizedBox(height: 12),
                SoftProgress(value: s.bloomedThisMonth / total, gradient: const LinearGradient(colors: [Color(0xFF7FDDB8), Color(0xFF5DB8EC)])),
              ]),
            ),
            _PersonTile(
              seed: s.mySeed,
              title: aliasOf(context, s.mySeed),
              subtitle: context.tr('myGarden'),
              streak: s.myStreak,
              atRisk: !s.keptThisMonth,
              me: true,
              onTap: () => Navigator.of(context).push(softRoute(const GardenVisitScreen())),
            ),
            for (final f in friends)
              _PersonTile(
                seed: f.seed,
                title: aliasOf(context, f.seed),
                subtitle: '🔥 ${s.togetherStreak(f)} ${context.tr('together')}',
                streak: f.streak,
                atRisk: !f.months.last,
                onTap: () => Navigator.of(context).push(softRoute(GardenVisitScreen(friend: f))),
              ),
            const SizedBox(height: 6),
            Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.center, children: [
              PrimaryButton(label: context.tr('addFriend'), icon: Icons.person_add_alt_1_rounded, onTap: () => addFriendDialog(context)),
              MyCodeChip(seed: s.mySeed),
            ]),
          ]);
        },
      ),
    );
  }
}

class _PersonTile extends StatelessWidget {
  const _PersonTile(
      {required this.seed, required this.title, required this.subtitle, required this.streak, required this.onTap, this.atRisk = false, this.me = false});
  final int seed, streak;
  final String title, subtitle;
  final VoidCallback onTap;
  final bool atRisk, me;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      margin: const EdgeInsets.only(bottom: 10),
      color: me ? RymaColors.roseSoft.withValues(alpha: 0.9) : null,
      onTap: () {
        RymaSfx.pop();
        onTap();
      },
      child: Row(children: [
        PinkyAvatar(seed: seed, size: 52, ring: me),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: RymaText.headline),
            Text(subtitle, style: RymaText.caption),
          ]),
        ),
        StreakBadge(n: streak, atRisk: atRisk),
        const SizedBox(width: 4),
        Icon(Directionality.of(context) == TextDirection.rtl ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, color: RymaColors.faint),
      ]),
    );
  }
}

/// "My friend code · PP-5821" — tap to copy.
class MyCodeChip extends StatelessWidget {
  const MyCodeChip({super.key, required this.seed});
  final int seed;

  @override
  Widget build(BuildContext context) {
    return SoftButton(
      label: '${context.tr('myCode')} · ${friendCode(seed)}',
      icon: Icons.copy_rounded,
      color: RymaColors.lilac,
      onTap: () {
        Clipboard.setData(ClipboardData(text: friendCode(seed)));
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, backgroundColor: RymaColors.ink, content: Text(context.tr('copied'))));
      },
    );
  }
}

/// Asks for a friend's code and adds her (demo: any code gives a friend; the real lookup goes through the API).
Future<void> addFriendDialog(BuildContext context) async {
  final ctrl = TextEditingController();
  final code = await showDialog<String>(
    context: context,
    builder: (_) => RymaLocalized(
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
        title: Text(context.tr('addFriend'), style: RymaText.title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.characters,
          decoration: InputDecoration(
            hintText: context.tr('codeHint'),
            filled: true,
            fillColor: RymaColors.lilacSoft,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
          ),
          onSubmitted: (v) => Navigator.of(context).pop(v),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('cancel'))),
          PrimaryButton(label: context.tr('add'), onTap: () => Navigator.of(context).pop(ctrl.text)),
        ],
      ),
    ),
  );
  // (ctrl is not disposed here: the closing dialog still reads it during its fade-out)
  if (code == null || code.trim().isEmpty || !context.mounted) return;
  // TODO(integration): look the code up through the API instead of generating the friend locally.
  final ok = PinkyPromiseStore.instance.addFriend(code);
  if (ok) RymaSfx.bloom();
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(behavior: SnackBarBehavior.floating, backgroundColor: RymaColors.ink, content: Text(context.tr(ok ? 'added' : 'already'))));
}
