import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import '../core/avatars.dart';
import '../core/constants.dart';
import '../core/app_strings.dart';
import '../models/user_profile.dart';
import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../services/settings_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import 'account_details_screen.dart';
import 'change_password_screen.dart';
import 'privacy_data_screen.dart';
import '../theme/app_theme.dart';

class ProfileScreen extends StatefulWidget {
  final UserProfile profile;
  const ProfileScreen({super.key, required this.profile});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final SettingsController _settings = SettingsController.instance;

  // Flux Firestore : le profil se met à jour en direct (série, mots, avatar…).
  late final Stream<UserProfile?> _profileStream =
  FirestoreService.instance.profileStream();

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

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _toggleReminders(bool value) async {
    final ok = await _settings.setRemindersEnabled(value);
    if (!ok && mounted) {
      _showMessage('Impossible de programmer le rappel. Vérifie que les notifications sont autorisées.');
    }
  }

  Future<void> _pickReminderTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _settings.reminderHour, minute: _settings.reminderMinute),
      // Sélecteur d'heure en AM / PM.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: false),
        child: child!,
      ),
    );
    if (picked == null) return;

    final ok = await _settings.setReminderTime(picked.hour, picked.minute);
    if (!ok && mounted) _showMessage('Impossible de reprogrammer le rappel.');
  }

  void _open(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);
    final s = AppStrings.of(context);

    return StreamBuilder<UserProfile?>(
      stream: _profileStream,
      initialData: widget.profile,
      builder: (context, snapshot) {
        final p = snapshot.data ?? widget.profile;

        return Scaffold(
          appBar: AppBar(title: Text(s('profile'))),
          body: ListenableBuilder(
            listenable: _settings,
            builder: (context, _) => ListView(padding: const EdgeInsets.all(AppDimensions.padding), children: [
              Center(
                child: GestureDetector(
                  onTap: () => _open(AccountDetailsScreen(profile: p)),
                  child: CircleAvatar(
                    radius: 48,
                    backgroundColor: AppColors.primaryLight,
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: KeepColors(child: Image.asset(avatarAsset(p.avatar), fit: BoxFit.contain)),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              Center(
                child: Text(
                  p.displayName.isEmpty ? s('learner') : p.displayName,
                  style: AppTextStyles.h2.copyWith(color: c.textPrimary),
                ),
              ),
              Center(child: Text(p.email, style: AppTextStyles.bodySecondary.copyWith(color: c.textSecondary))),
              const SizedBox(height: AppDimensions.spaceL),
              Row(children: [
                _Stat('Niveau', p.level ?? '—'),
                _Stat('XP', '${p.xp}'),
                _Stat('Série', '${p.streak} 🔥'),
              ]),
              const SizedBox(height: AppDimensions.spaceS),
              StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
                stream: FirebaseAuth.instance.currentUser == null
                    ? null
                    : FirebaseFirestore.instance
                        .collection('users')
                        .doc(FirebaseAuth.instance.currentUser!.uid)
                        .snapshots(),
                builder: (context, progressSnapshot) {
                  final data = progressSnapshot.data?.data() ?? <String, dynamic>{};
                  final completedUnits =
                      (data['completedUnits'] as List?)?.length ?? 0;
                  final completedModules =
                      (data['completedModules'] as List?)?.length ?? 0;

                  return Row(children: [
                    _Stat('Unités terminées', completedUnits.toString()),
                    _Stat('Mots maîtrisés', p.wordsMastered.toString()),
                    _Stat('Modules validés', completedModules.toString()),
                  ]);
                },
              ),
              const SizedBox(height: AppDimensions.spaceL),
              Text('Récompenses', style: AppTextStyles.label.copyWith(color: c.textPrimary)),
              const SizedBox(height: AppDimensions.spaceS),
              p.badges.isEmpty
                  ? Text('Gagne de l\'XP pour débloquer des badges !',
                  style: AppTextStyles.bodySecondary.copyWith(color: c.textSecondary))
                  : Wrap(spacing: 8, children: [
                for (final b in p.badges)
                  Chip(avatar: const Icon(Icons.workspace_premium, size: 18), label: Text(b)),
              ]),
              const Divider(height: 40),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.language),
                title: Text(s('nativeLanguage')),
                trailing: DropdownButton<String>(
                  value: _settings.localeCode,
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'fr', child: Text('Français')),
                    DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                    DropdownMenuItem(value: 'es', child: Text('Español')),
                    DropdownMenuItem(value: 'it', child: Text('Italiano')),
                    DropdownMenuItem(value: 'pt', child: Text('Português')),
                    DropdownMenuItem(value: 'ru', child: Text('Русский')),
                    DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
                    DropdownMenuItem(value: 'zh', child: Text('中文')),
                    DropdownMenuItem(value: 'ja', child: Text('日本語')),
                    DropdownMenuItem(value: 'ar', child: Text('العربية')),
                  ],
                  onChanged: (code) {
                    if (code != null) _settings.setLocale(code);
                  },
                ),
              ),
              const Divider(height: 40),
              // NOUVEAU : mode d'affichage
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primary,
                title: const Text('Mode sombre (bêta)'),
                value: _settings.themeMode == ThemeMode.dark,
                onChanged: (v) => _settings.setThemeMode(v ? ThemeMode.dark : ThemeMode.light),
              ),
              // NOUVEAU : son et prononciation
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primary,
                title: const Text('Son et prononciation'),
                subtitle: const Text('Lecture audio automatique des mots'),
                value: _settings.soundEnabled,
                onChanged: _settings.setSoundEnabled,
              ),
              // Rappel quotidien (existant) : l'heure est maintenant réglable et enregistrée.
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeThumbColor: AppColors.primary,
                title: Text('Rappel quotidien (${_settings.reminderLabel})'),
                value: _settings.remindersEnabled,
                onChanged: _toggleReminders,
              ),
              if (_settings.remindersEnabled)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Heure du rappel'),
                  trailing: Text(_settings.reminderLabel,
                      style: AppTextStyles.label.copyWith(color: AppColors.primary)),
                  onTap: _pickReminderTime,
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
              const Divider(height: 40),
              // NOUVEAU : compte
              Text('Compte', style: AppTextStyles.label.copyWith(color: c.textPrimary)),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.badge_outlined),
                title: const Text('Détails du compte'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(AccountDetailsScreen(profile: p)),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Changer le mot de passe'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(const ChangePasswordScreen()),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Confidentialité et données'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _open(const PrivacyDataScreen()),
              ),
              const SizedBox(height: AppDimensions.spaceL),
              OutlinedButton.icon(
                icon: const Icon(Icons.logout),
                label: const Text('Se déconnecter'),
                onPressed: () async {
                  Navigator.popUntil(context, (r) => r.isFirst); // revient à AuthGate
                  _settings.reset();
                  await FirebaseAuth.instance.signOut();
                },
              ),
              const SizedBox(height: AppDimensions.spaceM),
              Center(
                child: Text('FluIngUA v$kAppVersion',
                    style: AppTextStyles.bodySecondary.copyWith(fontSize: 12, color: c.textSecondary)),
              ),
            ]),
          ),
        );
      },
    );
  }
}



class _Stat extends StatelessWidget {
  final String label;
  final String value;

  const _Stat(this.label, this.value);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.all(AppDimensions.spaceM),
          decoration: BoxDecoration(
            color: AppPalette.of(context).primaryLight,
            borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
          ),
          child: Column(
            children: [
              Text(
                value,
                style: AppTextStyles.h2.copyWith(color: AppColors.primary),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySecondary.copyWith(
                  color: AppPalette.of(context).textSecondary,
                ),
              ),
            ],
          ),
        ),
      );
}
