
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';
import '../services/firestore_service.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();

  final fullNameController = TextEditingController();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();

  bool isLoading = false;
  bool obscurePassword = true;
  bool obscureConfirmPassword = true;

  bool get isStrongPassword {
    final p = passwordController.text;
    return p.length >= 8 &&
        RegExp(r'[A-Z]').hasMatch(p) &&
        RegExp(r'[a-z]').hasMatch(p) &&
        RegExp(r'[0-9]').hasMatch(p) &&
        RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\[\];]').hasMatch(p);
  }

  Future<void> signUp() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => isLoading = true);

    try {
      final name = fullNameController.text.trim();
      final email = emailController.text.trim();

      final credential =
          await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: email,
        password: passwordController.text,
      );

      await credential.user?.updateDisplayName(name);

      await FirestoreService.instance.createProfile(
        name: name,
        email: email,
      );

      if (!mounted) return;

      Navigator.popUntil(context, (route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        _showMessage(e.message ?? 'Erreur Firebase.');
      }
    } catch (e) {
      if (mounted) {
        _showMessage('Erreur : $e');
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Widget _fieldLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimensions.spaceS),
      child: Text(label, style: AppTextStyles.label),
    );
  }

  @override
  void dispose() {
    fullNameController.dispose();
    emailController.dispose();
    passwordController.dispose();
    confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.padding),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: AppDimensions.logoSize,
                    height: AppDimensions.logoSize,
                    decoration: const BoxDecoration(
                      color: AppColors.primaryLight,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Image.asset(
                        'assets/images/fox_logo_without_background.png',
                        width: AppDimensions.logoSize * 0.7,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.pets,
                          color: AppColors.primary,
                          size: 40,
                        ),
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: AppDimensions.spaceM),

                const Text(
                  'Rejoignez-nous',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.badge,
                ),

                const SizedBox(height: AppDimensions.spaceM),

                const Text(
                  'Crée ton compte',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h1,
                ),

                const SizedBox(height: AppDimensions.spaceS),

                const Text(
                  'Ton aventure en anglais commence ici.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),

                const SizedBox(height: AppDimensions.spaceXL),

                _fieldLabel('Nom complet'),
                TextFormField(
                  controller: fullNameController,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    hintText: 'Ex : Sarah Benali',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().length < 3) {
                      return 'Saisis ton nom complet.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel('Adresse e-mail'),
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: 'example@gmail.com',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    if (value == null ||
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(value.trim())) {
                      return 'Adresse e-mail invalide.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel('Mot de passe'),
                TextFormField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'Créer un mot de passe fort',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () => setState(
                        () => obscurePassword = !obscurePassword,
                      ),
                    ),
                  ),
                  validator: (_) => isStrongPassword
                      ? null
                      : 'Le mot de passe ne respecte pas les critères.',
                ),

                const SizedBox(height: AppDimensions.spaceS),

                _passwordRule('8 caractères minimum',
                    passwordController.text.length >= 8),
                _passwordRule('Une majuscule (A-Z)',
                    RegExp(r'[A-Z]').hasMatch(passwordController.text)),
                _passwordRule('Une minuscule (a-z)',
                    RegExp(r'[a-z]').hasMatch(passwordController.text)),
                _passwordRule('Un chiffre (0-9)',
                    RegExp(r'[0-9]').hasMatch(passwordController.text)),
                _passwordRule('Un caractère spécial',
                    RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\[\];]')
                        .hasMatch(passwordController.text)),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel('Confirmer le mot de passe'),
                TextFormField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirmPassword,
                  decoration: InputDecoration(
                    hintText: 'Retape ton mot de passe',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        obscureConfirmPassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () => setState(
                        () => obscureConfirmPassword =
                            !obscureConfirmPassword,
                      ),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Confirme ton mot de passe.';
                    }
                    if (value != passwordController.text) {
                      return 'Les mots de passe ne correspondent pas.';
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppDimensions.spaceXL),

                SizedBox(
                  height: AppDimensions.buttonHeight,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : signUp,
                    child: isLoading
                        ? const CircularProgressIndicator(
                            color: Colors.white,
                          )
                        : const Text('Créer mon compte'),
                  ),
                ),

                const SizedBox(height: AppDimensions.spaceL),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Text(
                      'Vous avez déjà un compte ? ',
                      style: AppTextStyles.bodySecondary,
                    ),
                    GestureDetector(
                      onTap: () {
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const LoginScreen(),
                          ),
                        );
                      },
                      child: Text(
                        'Se connecter',
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _passwordRule(String text, bool valid) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 5),
      child: Row(
        children: [
          Icon(
            valid ? Icons.check_circle : Icons.circle_outlined,
            size: 16,
            color: valid ? Colors.green : AppColors.textHint,
          ),
          const SizedBox(width: 8),
          Text(text, style: AppTextStyles.bodySecondary),
        ],
      ),
    );
  }
}
