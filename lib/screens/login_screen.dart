import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../theme/app_colors.dart';
import '../core/app_strings.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool isLoading = false;
  bool obscurePassword = true;

  Future<void> login() async {
    if (emailController.text.trim().isEmpty || passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saisis ton adresse e-mail et ton mot de passe.')),
      );
      return;
    }

    setState(() => isLoading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      
      if (!mounted) return;
      
      // 👇 L'ASTUCE EST ICI : On dépile tout pour revenir à l'AuthGate 
      // qui va automatiquement afficher le Dashboard !
      Navigator.popUntil(context, (route) => route.isFirst);
      
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        var message = e.message ?? 'Connexion impossible. Réessaie.';
        if (e.code == 'invalid-email') {
          message = 'L’adresse e-mail est invalide.';
        } else if (e.code == 'user-not-found') {
          message = 'Aucun compte ne correspond à cette adresse e-mail.';
        } else if (e.code == 'wrong-password' || e.code == 'invalid-credential') {
          message = 'Adresse e-mail ou mot de passe incorrect.';
        } else if (e.code == 'user-disabled') {
          message = 'Ce compte a été désactivé.';
        } else if (e.code == 'too-many-requests') {
          message = 'Trop de tentatives. Réessaie plus tard.';
        } else if (e.code == 'network-request-failed') {
          message = 'Connexion Internet indisponible. Vérifie ton réseau.';
        }
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erreur de connexion : $e')),
        );
      }
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context)('resetEmailPrompt'))));
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppStrings.of(context)('resetEmailSent'))),
        );
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message ?? 'Impossible d’envoyer l’e-mail.')),
        );
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppDimensions.padding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: AppDimensions.spaceXL),
              
              // Logo
              Center(
                child: Container(
                  width: AppDimensions.avatarSize,
                  height: AppDimensions.avatarSize,
                  decoration: const BoxDecoration(
                    color: AppColors.primaryLight,
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Image.asset(
                      'assets/images/fox_logo_without_background.png',
                      width: AppDimensions.avatarSize * 0.7,
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.pets, color: AppColors.primary, size: 40),
                    ),
                  ),
                ),
              ),
              
              const SizedBox(height: AppDimensions.spaceL),
              
              // Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spaceM, vertical: AppDimensions.spaceS),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
                  ),
                  child: Text(s('loginBadge'), style: AppTextStyles.badge),
                ),
              ),
              
              const SizedBox(height: AppDimensions.spaceM),
              
              // Titres
              Text(s('loginTitle'), textAlign: TextAlign.center, style: AppTextStyles.h1),
              const SizedBox(height: AppDimensions.spaceS),
              const Text('Continue là où tu t\'étais arrêté.', textAlign: TextAlign.center, style: AppTextStyles.bodySecondary),
              const SizedBox(height: AppDimensions.spaceXL),

              // Inputs
              Text(s('emailLabel'), style: AppTextStyles.label),
              const SizedBox(height: AppDimensions.spaceS),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: s('emailHint'),
                  prefixIcon: Icon(Icons.email_outlined, color: AppColors.textHint),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              
              Text(s('passwordLabel'), style: AppTextStyles.label),
              const SizedBox(height: AppDimensions.spaceS),
              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  hintText: s('passwordHint'),
                  prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textHint),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword ? Icons.visibility_off : Icons.visibility, color: AppColors.textHint),
                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),

              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _resetPassword,
                  child: Text(s('forgotPassword'), style: AppTextStyles.label.copyWith(color: AppColors.primary)),
                ),
              ),
              
              const SizedBox(height: AppDimensions.spaceM),

              // Bouton
              SizedBox(
                height: AppDimensions.buttonHeight,
                child: ElevatedButton(
                  onPressed: isLoading ? null : login,
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(s('loginButton')),
                ),
              ),

              const SizedBox(height: AppDimensions.spaceL),
              
              // Navigation vers Signup
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(s('noAccount') + ' ', style: AppTextStyles.bodySecondary),
                  GestureDetector(
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const SignupScreen()),
                      );
                    },
                    child: Text('S\'inscrire', style: AppTextStyles.label.copyWith(color: AppColors.primary)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}