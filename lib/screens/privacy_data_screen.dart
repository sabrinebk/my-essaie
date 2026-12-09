import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/settings_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';

/// Confidentialité et données : cache audio, données stockées, suppression du compte.
class PrivacyDataScreen extends StatefulWidget {
  const PrivacyDataScreen({super.key});

  @override
  State<PrivacyDataScreen> createState() => _PrivacyDataScreenState();
}

class _PrivacyDataScreenState extends State<PrivacyDataScreen> {
  int _cacheBytes = 0;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _refreshCache();
  }

  Future<void> _refreshCache() async {
    final bytes = await AudioService.instance.cacheSizeBytes();
    if (mounted) setState(() => _cacheBytes = bytes);
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Demande le mot de passe pour confirmer la suppression. Retourne null si annulé.
  Future<String?> _askPassword() {
    final controller = TextEditingController();

    return showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer mon compte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cette action est définitive : ton profil, ta progression et '
                  'ton XP seront supprimés. Saisis ton mot de passe pour confirmer.',
            ),
            const SizedBox(height: AppDimensions.spaceM),
            TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Mot de passe'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: const Text(
              'Supprimer',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final user = FirebaseAuth.instance.currentUser;
    final email = user?.email;

    if (user == null || email == null) return;

    final hasPassword =
    user.providerData.any((info) => info.providerId == 'password');

    if (!hasPassword) {
      _message('Suppression indisponible pour ce type de compte.');
      return;
    }

    final password = await _askPassword();

    if (password == null || password.isEmpty) return;

    setState(() => _deleting = true);

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: password),
      );

      // 1. Données Firestore (nécessite d'être encore connecté).
      await FirestoreService.instance.deleteUserData();

      // 2. Rappels locaux.
      try {
        await NotificationService.instance.cancelReminders();
      } catch (_) {}

      // 3. Compte d'authentification.
      await user.delete();

      SettingsController.instance.reset();

      if (!mounted) return;

      // AuthGate affiche l'écran d'accueil dès que l'utilisateur est déconnecté.
      Navigator.popUntil(context, (route) => route.isFirst);
    } on FirebaseAuthException catch (error) {
      if (mounted) {
        _message(
          error.code == 'wrong-password' || error.code == 'invalid-credential'
              ? 'Mot de passe incorrect.'
              : (error.message ?? 'Suppression impossible.'),
        );
      }
    } catch (error) {
      debugPrint('SUPPRESSION COMPTE : $error');
      if (mounted) _message('Suppression impossible : $error');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: const Text('Confidentialité et données'),
        backgroundColor: c.background,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.padding),
          children: [
            _Section(
              title: 'Sur cet appareil',
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Audios téléchargés'),
                subtitle: Text(
                  '${(_cacheBytes / 1024).toStringAsFixed(0)} Ko',
                ),
                trailing: TextButton(
                  onPressed: () async {
                    await AudioService.instance.clearCache();
                    await _refreshCache();
                  },
                  child: const Text('Vider'),
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),
            _Section(
              title: 'Tes données',
              child: Text(
                'FluIngUA enregistre ton adresse e-mail, ton surnom, ton '
                    'avatar, ta progression (niveau, XP, série, mots appris) et '
                    'tes réglages. Ces données ne servent qu\'à faire fonctionner '
                    'l\'application et ne sont visibles que par toi.\n\n'
                    'Tes réponses aux exercices peuvent être envoyées au service '
                    'd\'IA du backend pour générer des explications.',
                style: AppTextStyles.bodySecondary.copyWith(
                  color: c.textSecondary,
                  height: 1.5,
                ),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),
            _Section(
              title: 'Zone sensible',
              child: SizedBox(
                width: double.infinity,
                height: AppDimensions.buttonHeight,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.error,
                    side: const BorderSide(color: AppColors.error),
                  ),
                  icon: _deleting
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                      : const Icon(Icons.delete_outline),
                  label: const Text('Supprimer mon compte'),
                  onPressed: _deleting ? null : _deleteAccount,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final Widget child;

  const _Section({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppDimensions.spaceM),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTextStyles.h2.copyWith(
              fontSize: 18,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: AppDimensions.spaceS),
          child,
        ],
      ),
    );
  }
}
