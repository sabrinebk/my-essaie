import 'package:flutter/material.dart';
import '../core/avatars.dart';
import '../core/constants.dart';
import '../models/user_profile.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../data/learning_units.dart';
import '../services/path_logic.dart';
import 'learning_path_screen.dart';
import 'unit_screen.dart';
import 'profile_screen.dart';
import 'shadowing_screen.dart';

/// Page d'accueil (design) : en-tête, objectif du jour, carte « Commencer »,
/// compétences, puis accès aux activités.
/// Les cours et le jeu sont retirés : leurs liens restent ici et affichent « bientôt ».
class DashboardScreen extends StatelessWidget {
  final UserProfile profile;
  const DashboardScreen({super.key, required this.profile});

  void _soon(BuildContext context, String what) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text('$what : bientôt disponible.')));

  @override
  Widget build(BuildContext context) {
    final level = profile.level ?? 'A1';
    final unit = PathLogic.recommended(profile);
    final lessonNo = (PathLogic.activitiesDone(profile, unit) + 1).clamp(1, 3);
    final minutes = profile.todayMinutes;
    final remaining = (kDailyGoalMinutes - minutes).clamp(0, kDailyGoalMinutes).toInt();
    final pct = (minutes * 100 / kDailyGoalMinutes).clamp(0, 100).round();
    void open(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 28), children: [
          // ── En-tête : lune · série · XP · avatar
          Row(children: [
            IconButton(
              padding: EdgeInsets.zero,
              icon: const Icon(Icons.dark_mode_outlined, size: 26, color: AppColors.textPrimary),
              onPressed: () => _soon(context, 'Mode sombre'),
            ),
            const Spacer(),
            _Pill(icon: Icons.bolt, color: AppColors.primary, text: '${profile.streak}'),
            const SizedBox(width: 8),
            _Pill(icon: Icons.workspace_premium_outlined, color: const Color(0xFF00897B), text: '${profile.xp}'),
            const SizedBox(width: 12),
            GestureDetector(
              onTap: () => open(ProfileScreen(profile: profile)),
              child: Container(
                width: 54,
                height: 54,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.peach, width: 2),
                ),
                child: Image.asset(avatarAsset(profile.avatar), fit: BoxFit.contain),
              ),
            ),
          ]),
          const SizedBox(height: 18),
          Text('Bonjour, ${profile.displayName.isEmpty ? 'toi' : profile.displayName}',
              style: AppTextStyles.body.copyWith(fontSize: 15)),
          const SizedBox(height: 2),
          Text('Prête à progresser ?',
              style: AppTextStyles.h1.copyWith(fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
          const SizedBox(height: 18),

          // ── Objectif du jour
          _CardBox(
            border: AppColors.peach.withValues(alpha: 0.6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                _IconSquare(icon: Icons.star_border, bg: AppColors.peach, fg: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Objectif du jour',
                        style: AppTextStyles.label.copyWith(fontSize: 17, fontWeight: FontWeight.w800)),
                    Text('$minutes min sur $kDailyGoalMinutes min',
                        style: AppTextStyles.bodySecondary.copyWith(fontSize: 12)),
                  ]),
                ),
                Text('$pct%',
                    style: AppTextStyles.label.copyWith(fontSize: 16, color: AppColors.primary, fontWeight: FontWeight.w800)),
              ]),
              const SizedBox(height: 12),
              _Bar(value: pct / 100, color: AppColors.primary),
              const SizedBox(height: 10),
              Text(
                remaining == 0
                    ? 'Objectif atteint, bravo !'
                    : (remaining <= 5
                        ? 'Encore $remaining minute${remaining > 1 ? 's' : ''}, tu y es presque !'
                        : 'Encore $remaining minutes, continue comme ça !'),
                style: AppTextStyles.bodySecondary.copyWith(fontSize: 12),
              ),
            ]),
          ),
          const SizedBox(height: 20),

          // ── Carte principale : prochaine unité conseillée du parcours
          GestureDetector(
            onTap: () => open(UnitScreen(unitId: unit.id)),
            child: Container(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFFFB394), Color(0xFFFF6A2B), Color(0xFFFF5A14)],
                  stops: [0, 0.35, 1],
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Niveau ${unit.level} – Unité ${unit.number}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                Text(unit.title,
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.15)),
                const SizedBox(height: 8),
                Text(unit.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 12)),
                const SizedBox(height: 16),
                Row(children: [
                  const Icon(Icons.access_time, color: Colors.white, size: 16),
                  const SizedBox(width: 6),
                  const Text('15 min', style: TextStyle(color: Colors.white, fontSize: 12)),
                  const Spacer(),
                  Text('Leçon $lessonNo sur 3', style: const TextStyle(color: Colors.white, fontSize: 12)),
                ]),
                const SizedBox(height: 14),
                Container(
                  height: 50,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(30)),
                  child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text('Commencer',
                        style: TextStyle(color: AppColors.primary, fontSize: 18, fontWeight: FontWeight.w800)),
                    SizedBox(width: 8),
                    Icon(Icons.arrow_forward, color: AppColors.primary),
                  ]),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 24),

          // ── Tes compétences
          Row(children: [
            Text('Tes compétences', style: AppTextStyles.h2.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
            const Spacer(),
            GestureDetector(
              onTap: () => open(const LearningPathScreen()),
              child: Text('Tout voir',
                  style: AppTextStyles.label.copyWith(color: AppColors.primary, fontSize: 14)),
            ),
          ]),
          const SizedBox(height: 12),
          _CardBox(
            border: AppColors.border.withValues(alpha: 0.6),
            child: Column(children: [
              _SkillRow('Écoute', profile.skill('listening'), AppColors.purple, AppColors.purpleLight),
              const SizedBox(height: 16),
              _SkillRow('Compréhension', profile.skill('comprehension'), AppColors.teal, AppColors.tealLight),
              const SizedBox(height: 16),
              _SkillRow('Prononciation', profile.skill('pronunciation'), AppColors.primary, AppColors.peach),
            ]),
          ),
          const SizedBox(height: 24),

          // ── Activités
          Text('S\'entraîner', style: AppTextStyles.h2.copyWith(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          _ActivityTile(Icons.route, 'Parcours d\'apprentissage', 'Unités CEFR : écoute, compréhension, shadowing',
              AppColors.primary, AppColors.peach, () => open(const LearningPathScreen())),
          _ActivityTile(Icons.mic_none, 'Voice Shadowing', '10 textes de séries pour le niveau $level',
              AppColors.purple, AppColors.purpleLight, () {
            final texts = shadowingForLevel(level);
            final done = <String>{for (final u in unitsForLevel(level)) ...profile.shadowDone(u.id)};
            open(ShadowingScreen(texts: texts, doneIds: done, title: 'Shadowing $level'));
          }),
          _ActivityTile(Icons.sports_esports_outlined, 'Jeux', 'Apprends en t\'amusant',
              AppColors.teal, AppColors.tealLight, () => _soon(context, 'Les jeux')),
        ]),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  const _Pill({required this.icon, required this.color, required this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: AppColors.pillBg, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 4),
          Text(text, style: AppTextStyles.label.copyWith(fontSize: 15)),
        ]),
      );
}

class _CardBox extends StatelessWidget {
  final Widget child;
  final Color border;
  const _CardBox({required this.child, required this.border});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border),
        ),
        child: child,
      );
}

class _IconSquare extends StatelessWidget {
  final IconData icon;
  final Color bg, fg;
  const _IconSquare({required this.icon, required this.bg, required this.fg});

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: fg),
      );
}

class _Bar extends StatelessWidget {
  final double value;
  final Color color;
  const _Bar({required this.value, required this.color});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: LinearProgressIndicator(
          value: value,
          minHeight: 9,
          color: color,
          backgroundColor: AppColors.barBg,
        ),
      );
}

class _SkillRow extends StatelessWidget {
  final String name;
  final int value;
  final Color color, light;
  const _SkillRow(this.name, this.value, this.color, this.light);

  @override
  Widget build(BuildContext context) => Column(children: [
        Row(children: [
          _IconSquare(icon: Icons.star_border, bg: light, fg: color),
          const SizedBox(width: 12),
          Expanded(child: Text(name, style: AppTextStyles.label.copyWith(fontSize: 17, fontWeight: FontWeight.w800))),
          Text('$value%', style: AppTextStyles.label.copyWith(fontSize: 15, color: color)),
        ]),
        const SizedBox(height: 10),
        _Bar(value: value / 100, color: color),
      ]);
}

class _ActivityTile extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final Color color, light;
  final VoidCallback onTap;
  const _ActivityTile(this.icon, this.title, this.subtitle, this.color, this.light, this.onTap);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
            ),
            child: Row(children: [
              _IconSquare(icon: icon, bg: light, fg: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(title, style: AppTextStyles.label.copyWith(fontSize: 16, fontWeight: FontWeight.w800)),
                  Text(subtitle, style: AppTextStyles.bodySecondary.copyWith(fontSize: 12)),
                ]),
              ),
              const Icon(Icons.chevron_right, color: AppColors.textHint),
            ]),
          ),
        ),
      );
}
