import 'package:flutter/material.dart';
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
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final confirmPasswordController = TextEditingController();
  bool isLoading = false;
  bool obscurePassword = true;

  Future<void> signUp() async {
    // ... (Logique Firebase inchangée)
    if (emailController.text.trim().isEmpty ||
        passwordController.text.isEmpty) {
      _showMessage('Veuillez remplir tous les champs.');
      return;
    }
    setState(() => isLoading = true);
    try {
      await FirebaseAuth.instance.createUserWithEmailAndPassword(
        email: emailController.text.trim(),
        password: passwordController.text,
      );
      // Crée le profil Firestore vide : AuthGate affichera « Crée ton profil » (avatar + surnom)
      await FirestoreService.instance.createProfile(
        name: '',
        email: emailController.text.trim(),
      );
      if (mounted) Navigator.popUntil(context, (route) => route.isFirst);
    } on FirebaseAuthException catch (e) {
      if (mounted) _showMessage(e.message ?? 'Erreur');
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Logo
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
                      errorBuilder: (context, error, stackTrace) => const Icon(Icons.pets, color: AppColors.primary, size: 40),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),

              // Badge
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spaceM, vertical: AppDimensions.spaceS),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight,
                    borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
                  ),
                  child: const Text('Rejoignez-nous', style: AppTextStyles.badge),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              
              // Titres
              Text('Crée ton compte', textAlign: TextAlign.center, style: AppTextStyles.h1),
              const SizedBox(height: AppDimensions.spaceS),
              Text('Ton aventure en anglais commence ici.', textAlign: TextAlign.center, style: AppTextStyles.bodySecondary),
              const SizedBox(height: AppDimensions.spaceXL),

              // Google
              SizedBox(
                width: double.infinity,
                height: AppDimensions.buttonHeight,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
                    ),
                    side: const BorderSide(color: AppColors.border),
                  ),
                  onPressed: () {},
                  icon: const Icon(Icons.g_mobiledata, size: 32, color: Colors.blue),
                  label: const Text('Continuer avec Google', style: AppTextStyles.body),
                ),
              ),

              const SizedBox(height: AppDimensions.spaceL),
              Row(
                children: [
                  const Expanded(child: Divider(color: AppColors.border)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: AppDimensions.spaceM),
                    child: Text('ou continuer avec', style: AppTextStyles.bodySecondary),
                  ),
                  const Expanded(child: Divider(color: AppColors.border)),
                ],
              ),
              const SizedBox(height: AppDimensions.spaceL),

              // Inputs (Utilisent l'InputDecorationTheme du fichier app_theme.dart)
              Text('Adresse e-mail', style: AppTextStyles.label),
              const SizedBox(height: AppDimensions.spaceS),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  hintText: 'Camelia@gmail.com',
                  prefixIcon: Icon(Icons.email_outlined, color: AppColors.textHint),
                ),
              ),
              const SizedBox(height: AppDimensions.spaceM),
              
              Text('Créer un mot de passe', style: AppTextStyles.label),
              const SizedBox(height: AppDimensions.spaceS),
              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  hintText: '8 caractères minimum',
                  prefixIcon: const Icon(Icons.lock_outline, color: AppColors.textHint),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword ? Icons.visibility_off : Icons.visibility, color: AppColors.textHint),
                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),

              const SizedBox(height: AppDimensions.spaceXL),

              // Bouton
              SizedBox(
                height: AppDimensions.buttonHeight,
                child: ElevatedButton(
                  onPressed: isLoading ? null : signUp,
                  child: isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('Créer mon compte'),
                ),
              ),

              const SizedBox(height: AppDimensions.spaceL),
              
              // Navigation vers Login
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text('Vous avez un compte déjà ? ', style: AppTextStyles.bodySecondary),
                  GestureDetector(
                    onTap: () {
                      Navigator.pushReplacement(
                        context,
                        MaterialPageRoute(builder: (context) => const LoginScreen()),
                      );
                    },
                    child: Text('Se connecter', style: AppTextStyles.label.copyWith(color: AppColors.primary)),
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