import 'package:material_ui/material_ui.dart';
import '../core/avatars.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';
import '../theme/app_theme.dart';

/// Étape « Crée ton profil » : choix de l'avatar + surnom, juste après l'inscription.
class ProfileSetupScreen extends StatefulWidget {
  const ProfileSetupScreen({super.key});

  @override
  State<ProfileSetupScreen> createState() => _ProfileSetupScreenState();
}

class _ProfileSetupScreenState extends State<ProfileSetupScreen> {
  final _nickname = TextEditingController();
  String _avatar = kAvatarIds.first;
  bool _saving = false;

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final name = _nickname.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Choisis un surnom pour continuer.')));
      return;
    }
    setState(() => _saving = true);
    try {
      // AuthGate écoute Firestore : il passe tout seul au test de niveau.
      await FirestoreService.instance.saveProfileSetup(nickname: name, avatar: _avatar);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Erreur : $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: AppDimensions.padding, vertical: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SizedBox(height: AppDimensions.spaceM),
            Text('FAISONS CONNAISSANCE',
                textAlign: TextAlign.center,
                style: AppTextStyles.badge.copyWith(fontSize: 13, letterSpacing: 1)),
            const SizedBox(height: AppDimensions.spaceM),
            Text('Crée ton profil',
                textAlign: TextAlign.center, style: AppTextStyles.h1.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: AppDimensions.spaceS),
            Text('Choisis ton compagnon de route et le surnom\nqu\'on utilisera',
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(fontSize: 15, height: 1.35)),
            const SizedBox(height: AppDimensions.spaceL),

            // Grand avatar sélectionné
            Center(
              child: Container(
                width: 136,
                height: 136,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.primary, width: 3),
                ),
                child: KeepColors(child: Image.asset(avatarAsset(_avatar), fit: BoxFit.contain)),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),

            // Miniatures
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (final id in kAvatarIds)
                  GestureDetector(
                    onTap: () => setState(() => _avatar = id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      width: 48,
                      height: 48,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _avatar == id ? AppColors.primary : const Color(0xFFF1E6E0),
                          width: _avatar == id ? 2 : 1,
                        ),
                      ),
                      child: KeepColors(child: Image.asset(avatarAsset(id), fit: BoxFit.contain)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppDimensions.spaceXL),

            Text('Votre surnom', style: AppTextStyles.label.copyWith(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: AppDimensions.spaceS),
            TextField(
              controller: _nickname,
              textCapitalization: TextCapitalization.words,
              maxLength: 20,
              decoration: const InputDecoration(
                counterText: '',
                filled: true,
                fillColor: Colors.white,
                hintText: 'Camelia',
                prefixIcon: Icon(Icons.person_outline, color: AppColors.primary),
              ),
            ),
            const SizedBox(height: AppDimensions.spaceM),

            // Bandeau « Presque prêt ! »
            Container(
              padding: const EdgeInsets.all(AppDimensions.spaceM),
              decoration: BoxDecoration(
                color: AppColors.hintBg,
                borderRadius: BorderRadius.circular(AppDimensions.borderRadius),
                border: Border.all(color: const Color(0xFFF6E7B4)),
              ),
              child: Row(children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                      color: const Color(0xFFFCE6A3), borderRadius: BorderRadius.circular(10)),
                  child: const Icon(Icons.star_border, color: AppColors.primary),
                ),
                const SizedBox(width: AppDimensions.spaceM),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Presque prêt !',
                        style: AppTextStyles.label.copyWith(fontSize: 13, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text('Un petit test nous aidera à créer le parcours idéal pour toi.',
                        style: AppTextStyles.bodySecondary.copyWith(fontSize: 12, color: const Color(0xFF8A6D1B))),
                  ]),
                ),
              ]),
            ),
            const SizedBox(height: AppDimensions.spaceXL),
            AppButton(
              text: 'Continuer vers le test',
              trailingIcon: Icons.arrow_forward,
              isLoading: _saving,
              onPressed: _continue,
            ),
          ]),
        ),
      ),
    );
  }
}
