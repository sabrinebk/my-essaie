import 'package:material_ui/material_ui.dart';

import '../core/avatars.dart';
import '../models/user_profile.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import '../theme/app_theme.dart';

/// Modifier le surnom et l'avatar. L'e-mail est affiché en lecture seule.
class AccountDetailsScreen extends StatefulWidget {
  final UserProfile profile;

  const AccountDetailsScreen({super.key, required this.profile});

  @override
  State<AccountDetailsScreen> createState() => _AccountDetailsScreenState();
}

class _AccountDetailsScreenState extends State<AccountDetailsScreen> {
  late final TextEditingController _nickname =
  TextEditingController(text: widget.profile.displayName);

  late String _avatar =
  widget.profile.avatar.isEmpty ? kAvatarIds.first : widget.profile.avatar;

  late final TextEditingController _email =
  TextEditingController(text: widget.profile.email);

  bool _saving = false;

  @override
  void dispose() {
    _nickname.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nickname.text.trim();

    if (name.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Le surnom doit contenir au moins 2 caractères.')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      await FirestoreService.instance.updateProfileInfo(
        name: name,
        avatar: _avatar,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil mis à jour.')),
      );
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible d’enregistrer : $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: const Text('Détails du compte'),
        backgroundColor: c.background,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppDimensions.padding),
          children: [
            Center(
              child: Container(
                width: 120,
                height: 120,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.primary, width: 3),
                ),
                child: KeepColors(child: Image.asset(avatarAsset(_avatar), fit: BoxFit.contain)),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppDimensions.spaceS,
              runSpacing: AppDimensions.spaceS,
              children: [
                for (final id in kAvatarIds)
                  GestureDetector(
                    onTap: () => setState(() => _avatar = id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 52,
                      height: 52,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: c.surface,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _avatar == id ? AppColors.primary : c.border,
                          width: _avatar == id ? 2 : 1,
                        ),
                      ),
                      child: KeepColors(child: Image.asset(avatarAsset(id), fit: BoxFit.contain)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            Text(
              'Surnom',
              style: AppTextStyles.label.copyWith(
                fontSize: 16,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: AppDimensions.spaceS),
            TextField(
              controller: _nickname,
              textCapitalization: TextCapitalization.words,
              maxLength: 20,
              decoration: const InputDecoration(
                counterText: '',
                prefixIcon: Icon(Icons.person_outline, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),
            Text(
              'Adresse e-mail',
              style: AppTextStyles.label.copyWith(
                fontSize: 16,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: AppDimensions.spaceS),
            TextField(
              enabled: false,
              controller: _email,
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.mail_outline, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            AppButton(
              text: 'Enregistrer',
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
