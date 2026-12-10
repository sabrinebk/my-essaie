import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; 
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart'; 
import 'firebase_options.dart';
import 'theme/app_theme.dart'; 
import 'theme/app_colors.dart'; 

import 'screens/welcome_screen.dart'; 
import 'models/user_profile.dart';
import 'screens/dashboard_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/placement_test_screen.dart';
import 'services/firestore_service.dart';
import 'services/notification_service.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 👈 1. Make the phone's status bar (battery, time) transparent & stylish
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark, // Dark icons for light background
    ),
  );

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await NotificationService.instance.init();

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'FluIngUA',
      
      // 👈 2. Apply the professional theme
      theme: AppTheme.lightTheme,

      // 👈 3. Use AuthGate to handle logged-in vs logged-out states
      home: const AuthGate(),
    );
  }
}

/// This widget listens to Firebase and automatically 
/// shows the Dashboard if logged in, or Welcome if logged out.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. Still checking auth state (loading)
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(
                color: AppColors.primary, // Matches your brand color
                strokeWidth: 3,
              ),
            ),
          );
        }

        // 2. Connecté -> on écoute son profil Firestore
        if (snapshot.hasData) {
          return StreamBuilder<UserProfile?>(
            stream: FirestoreService.instance.profileStream(),
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                );
              }
              final profile = snap.data!;
              // 1) avatar + surnom  2) test de positionnement  3) accueil
              if (profile.avatar == null) return const ProfileSetupScreen();
              if (profile.level == null) return const PlacementTestScreen();
              return DashboardScreen(profile: profile);
            },
          );
        }

        // 3. User is NOT logged in -> Go to Welcome Screen
        return const WelcomeScreen();
      },
    );
  }
}