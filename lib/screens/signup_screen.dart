
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../theme/app_colors.dart';
import '../core/app_strings.dart';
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
    final s = AppStrings.of(context);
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

                Text(
                  s('signupBadge'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.badge,
                ),

                const SizedBox(height: AppDimensions.spaceM),

                Text(
                  s('signupTitle'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.h1,
                ),

                const SizedBox(height: AppDimensions.spaceS),

                Text(
                  s('signupSubtitle'),
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySecondary,
                ),

                const SizedBox(height: AppDimensions.spaceXL),

                _fieldLabel(s('fullName')),
                TextFormField(
                  controller: fullNameController,
                  keyboardType: TextInputType.name,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    hintText: s('fullNameHint'),
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().length < 3) {
                      return s('fullNameError');
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel(s('emailLabel')),
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  decoration: InputDecoration(
                    hintText: s('emailHint'),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (value) {
                    if (value == null ||
                        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                            .hasMatch(value.trim())) {
                      return s('invalidEmail');
                    }
                    return null;
                  },
                ),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel(s('passwordLabel')),
                TextFormField(
                  controller: passwordController,
                  obscureText: obscurePassword,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: s('createStrongPassword'),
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
                      : s('passwordCriteriaError'),
                ),

                const SizedBox(height: AppDimensions.spaceS),

                _passwordRule(s('passwordMin'),
                    passwordController.text.length >= 8),
                _passwordRule(s('passwordUpper'),
                    RegExp(r'[A-Z]').hasMatch(passwordController.text)),
                _passwordRule(s('passwordLower'),
                    RegExp(r'[a-z]').hasMatch(passwordController.text)),
                _passwordRule(s('passwordNumber'),
                    RegExp(r'[0-9]').hasMatch(passwordController.text)),
                _passwordRule(s('passwordSpecial'),
                    RegExp(r'[!@#$%^&*(),.?":{}|<>_\-+=/\\[\];]')
                        .hasMatch(passwordController.text)),

                const SizedBox(height: AppDimensions.spaceM),

                _fieldLabel(s('confirmPassword')),
                TextFormField(
                  controller: confirmPasswordController,
                  obscureText: obscureConfirmPassword,
                  decoration: InputDecoration(
                    hintText: s('repeatPassword'),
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
                      return s('confirmPasswordError');
                    }
                    if (value != passwordController.text) {
                      return s('passwordMismatch');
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
                        : Text(s('createAccount')),
                  ),
                ),

                const SizedBox(height: AppDimensions.spaceL),

                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      s('alreadyHaveAccount') + ' ',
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
                        s('loginButton'),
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
