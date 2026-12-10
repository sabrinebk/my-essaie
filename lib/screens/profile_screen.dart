import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../core/avatars.dart';
import '../models/user_profile.dart';
import '../services/audio_service.dart';
import '../services/notification_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfile profile;
  const ProfileScreen({super.key, required this.profile});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _reminders = false;
  int _cacheBytes = 0;

  @override
  void initState() {
    super.initState();
    _refreshCache();
  }

  Future<void> _refreshCache() async {
    final b = await AudioService.instance.cacheSizeBytes();
    if (mounted) setState(() => _cacheBytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.profile;
    return Scaffold(
      appBar: AppBar(title: const Text('Profil')),
      body: ListView(padding: const EdgeInsets.all(AppDimensions.padding), children: [
        Center(
          child: CircleAvatar(
            radius: 48,
            backgroundColor: AppColors.primaryLight,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Image.asset(avatarAsset(p.avatar), fit: BoxFit.contain),
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.spaceM),
        Center(child: Text(p.displayName.isEmpty ? 'Apprenant' : p.displayName, style: AppTextStyles.h2)),
        Center(child: Text(p.email, style: AppTextStyles.bodySecondary)),
        const SizedBox(height: AppDimensions.spaceL),
        Row(children: [
          _Stat('Niveau', p.level ?? '—'),
          _Stat('XP', '${p.xp}'),
          _Stat('Série', '${p.streak} 🔥'),
        ]),
        const SizedBox(height: AppDimensions.spaceL),
        Text('Récompenses', style: AppTextStyles.label),
        const SizedBox(height: AppDimensions.spaceS),
        p.badges.isEmpty
            ? Text('Gagne de l\'XP pour débloquer des badges !', style: AppTextStyles.bodySecondary)
            : Wrap(spacing: 8, children: [for (final b in p.badges) Chip(avatar: const Icon(Icons.workspace_premium, size: 18), label: Text(b))]),
        const Divider(height: 40),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.primary,
          title: const Text('Rappel quotidien (19h)'),
          value: _reminders,
          onChanged: (v) async {
            setState(() => _reminders = v);
            v
                ? await NotificationService.instance.scheduleDailyReminder()
                : await NotificationService.instance.cancelReminders();
          },
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Audios téléchargés'),
          subtitle: Text('${(_cacheBytes / 1024).toStringAsFixed(0)} Ko sur l\'appareil'),
          trailing: TextButton(
            onPressed: () async { await AudioService.instance.clearCache(); _refreshCache(); },
            child: const Text('Vider'),
          ),
        ),
        const SizedBox(height: AppDimensions.spaceL),
        OutlinedButton.icon(
          icon: const Icon(Icons.logout),
          label: const Text('Se déconnecter'),
          onPressed: () async {
            Navigator.popUntil(context, (r) => r.isFirst); // revient à AuthGate
            await FirebaseAuth.instance.signOut();
          },
        ),
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final String label, value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(AppDimensions.spaceM),
          decoration: BoxDecoration(
              color: AppColors.primaryLight, borderRadius: BorderRadius.circular(AppDimensions.borderRadius)),
          child: Column(children: [
            Text(value, style: AppTextStyles.h2.copyWith(color: AppColors.primary)),
            Text(label, style: AppTextStyles.bodySecondary),
          ]),
        ),
      );
}
