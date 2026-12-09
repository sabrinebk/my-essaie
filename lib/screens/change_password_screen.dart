import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_palette.dart';
import '../theme/app_text_styles.dart';
import '../widgets/app_button.dart';

/// Changement de mot de passe (nécessite le mot de passe actuel).
class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _current = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();

  bool _hideCurrent = true;
  bool _hideNew = true;
  bool _saving = false;

  User? get _user => FirebaseAuth.instance.currentUser;

  bool get _hasPassword =>
      _user?.providerData.any((info) => info.providerId == 'password') ?? false;

  @override
  void dispose() {
    _current.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _errorText(FirebaseAuthException error) {
    switch (error.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Mot de passe actuel incorrect.';
      case 'weak-password':
        return 'Le nouveau mot de passe est trop faible.';
      case 'too-many-requests':
        return 'Trop de tentatives. Réessaie dans quelques minutes.';
      case 'requires-recent-login':
        return 'Reconnecte-toi puis réessaie.';
      default:
        return error.message ?? 'Une erreur est survenue.';
    }
  }

  Future<void> _save() async {
    final user = _user;
    final email = user?.email;

    if (user == null || email == null) return;

    if (_current.text.isEmpty) {
      _message('Saisis ton mot de passe actuel.');
      return;
    }

    if (_new.text.length < 8) {
      _message('Le nouveau mot de passe doit contenir au moins 8 caractères.');
      return;
    }

    if (_new.text != _confirm.text) {
      _message('Les deux mots de passe ne correspondent pas.');
      return;
    }

    if (_new.text == _current.text) {
      _message('Le nouveau mot de passe doit être différent de l’actuel.');
      return;
    }

    setState(() => _saving = true);

    try {
      await user.reauthenticateWithCredential(
        EmailAuthProvider.credential(email: email, password: _current.text),
      );
      await user.updatePassword(_new.text);

      if (!mounted) return;

      _message('Mot de passe modifié.');
      Navigator.pop(context);
    } on FirebaseAuthException catch (error) {
      if (mounted) _message(_errorText(error));
    } catch (error) {
      if (mounted) _message('Erreur : $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _sendResetEmail() async {
    final email = _user?.email;

    if (email == null) return;

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) _message('E-mail de réinitialisation envoyé à $email.');
    } on FirebaseAuthException catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Widget _passwordField({
    required String label,
    required TextEditingController controller,
    required bool hidden,
    VoidCallback? onToggle,
  }) {
    final c = AppPalette.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTextStyles.label.copyWith(
            fontSize: 16,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(height: AppDimensions.spaceS),
        TextField(
          controller: controller,
          obscureText: hidden,
          decoration: InputDecoration(
            hintText: '8 caractères minimum',
            prefixIcon: const Icon(
              Icons.lock_outline,
              color: AppColors.primary,
            ),
            suffixIcon: onToggle == null
                ? null
                : IconButton(
              icon: Icon(
                hidden ? Icons.visibility_off : Icons.visibility,
              ),
              onPressed: onToggle,
            ),
          ),
        ),
        const SizedBox(height: AppDimensions.spaceM),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppPalette.of(context);

    return Scaffold(
      backgroundColor: c.background,
      appBar: AppBar(
        title: const Text('Changer le mot de passe'),
        backgroundColor: c.background,
      ),
      body: SafeArea(
        child: _hasPassword
            ? ListView(
          padding: const EdgeInsets.all(AppDimensions.padding),
          children: [
            _passwordField(
              label: 'Mot de passe actuel',
              controller: _current,
              hidden: _hideCurrent,
              onToggle: () =>
                  setState(() => _hideCurrent = !_hideCurrent),
            ),
            _passwordField(
              label: 'Nouveau mot de passe',
              controller: _new,
              hidden: _hideNew,
              onToggle: () => setState(() => _hideNew = !_hideNew),
            ),
            _passwordField(
              label: 'Confirmer le nouveau mot de passe',
              controller: _confirm,
              hidden: _hideNew,
            ),
            const SizedBox(height: AppDimensions.spaceS),
            AppButton(
              text: 'Modifier le mot de passe',
              isLoading: _saving,
              onPressed: _saving ? null : _save,
            ),
            TextButton(
              onPressed: _saving ? null : _sendResetEmail,
              child: const Text('Mot de passe oublié ? Recevoir un e-mail'),
            ),
          ],
        )
            : Center(
          child: Padding(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: Text(
              'Ton compte est connecté via un autre fournisseur '
                  '(Google, par exemple) : le mot de passe se gère chez lui.',
              textAlign: TextAlign.center,
              style: AppTextStyles.bodySecondary.copyWith(
                color: c.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
