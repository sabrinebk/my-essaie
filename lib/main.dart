import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'firebase_options.dart';

import 'theme/app_theme.dart';
import 'theme/app_colors.dart';

import 'models/user_profile.dart';

import 'services/firestore_service.dart';
import 'services/settings_controller.dart';
import 'core/app_strings.dart';

import 'screens/welcome_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/placement_test_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/learn_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/unit_list_screen.dart';
import 'screens/unit_details_screen.dart';
import 'screens/games_screen.dart';

// MAIN

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  await SettingsController.instance.loadLocal();

  runApp(const MyApp());
}

// APP

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    // Le thème (clair / sombre) vient des réglages de l'utilisateur (Profil).
    return ListenableBuilder(
      listenable: SettingsController.instance,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'FluIngUA',
        locale: Locale(SettingsController.instance.localeCode),
        supportedLocales: SettingsController.supportedLocales,
        localizationsDelegates: [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
        ],
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: SettingsController.instance.themeMode,
        // Mode sombre global : filtre appliqué sur toute l'app (voir app_theme.dart).
        builder: AppTheme.appBuilder,
        home: const AuthGate(),
      ),
    );
  }
}

// AUTH GATE

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, authSnapshot) {
        if (authSnapshot.connectionState ==
            ConnectionState.waiting) {
          return const LoadingScreen();
        }

        final user = authSnapshot.data;

        if (user == null) {
          return const WelcomeScreen();
        }

        return StreamBuilder<
            DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirestoreService.instance
              .watchUserProfile(user.uid),
          builder: (context, profileSnapshot) {
            if (profileSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const LoadingScreen();
            }

            if (profileSnapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(
                      'Erreur de chargement du profil : '
                          '${profileSnapshot.error}',
                    ),
                  ),
                ),
              );
            }

            if (!profileSnapshot.hasData ||
                !profileSnapshot.data!.exists) {
              return const ProfileSetupScreen();
            }

            final data = profileSnapshot.data!.data();

            if (data == null ||
                data['profileSetupCompleted'] != true) {
              return const ProfileSetupScreen();
            }

            if (data['placementCompleted'] != true) {
              return const PlacementTestScreen();
            }

            final profile = UserProfile.fromMap(
              user.uid,
              data,
            );

            return MainNavigation(
              key: ValueKey(user.uid),
              profile: profile,
            );
          },
        );
      },
    );
  }
}

// LOADING SCREEN

class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: CircularProgressIndicator(
          color: AppColors.primary,
        ),
      ),
    );
  }
}

// MAIN NAVIGATION

class MainNavigation extends StatefulWidget {
  final UserProfile profile;

  const MainNavigation({
    super.key,
    required this.profile,
  });

  @override
  State<MainNavigation> createState() =>
      _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();

    // Applique les réglages enregistrés (thème, son, rappel).
    SettingsController.instance.applyFromProfile(widget.profile.settings);
  }

  final GlobalKey<NavigatorState> _learnNavigatorKey =
  GlobalKey<NavigatorState>();

  void _openCurrentLevel() {
    final levelId = (widget.profile.level ?? 'A1').toUpperCase();
    setState(() => _currentIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _learnNavigatorKey.currentState?.push(MaterialPageRoute(
        builder: (_) => UnitListScreen(levelId: levelId, levelName: levelId),
      ));
    });
  }

  Future<void> _continueCurrentModule() async {
    final fallbackLevel = (widget.profile.level ?? 'A1').toUpperCase();
    Map<String, dynamic>? next;
    try {
      next = await FirestoreService.instance.getNextIncompleteUnit();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Impossible de retrouver ta prochaine leçon : $error')),
      );
    }

    if (!mounted) return;
    final destination = next;
    setState(() => _currentIndex = 1);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = _learnNavigatorKey.currentState;
      if (navigator == null) return;

      if (destination != null && destination['moduleId'] != null) {
        navigator.push(MaterialPageRoute(
          builder: (_) => UnitDetailsScreen(
            unitTitle: destination['title'] as String,
            unitNumber: destination['number'] as String,
            unitId: destination['unitId'] as String,
            levelId: destination['levelId'] as String,
            levelName: destination['levelName'] as String,
            initialModuleId: destination['moduleId'] as String,
          ),
        ));
      } else {
        navigator.push(MaterialPageRoute(
          builder: (_) => UnitListScreen(
            levelId: fallbackLevel,
            levelName: fallbackLevel,
          ),
        ));
      }
    });
  }

  List<Widget> get _screens => [
    DashboardScreen(
      profile: widget.profile,
      onViewPath: _openCurrentLevel,
      onContinueLearning: _continueCurrentModule,
    ),

    Navigator(
      key: _learnNavigatorKey,
      onGenerateRoute: (settings) {
        return MaterialPageRoute(
          settings: settings,
          builder: (_) => const LearnScreen(),
        );
      },
    ),

    GamesScreen(
      profile: widget.profile,
    ),

    ProfileScreen(
      profile: widget.profile,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;

        if (_currentIndex == 1 &&
            (_learnNavigatorKey.currentState?.canPop() ??
                false)) {
          _learnNavigatorKey.currentState!.pop();
          return;
        }

        if (_currentIndex != 0) {
          setState(() {
            _currentIndex = 0;
          });
        }
      },
      child: Scaffold(
        body: IndexedStack(
          index: _currentIndex,
          children: _screens,
        ),
        bottomNavigationBar: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          currentIndex: _currentIndex,
          selectedItemColor: AppColors.primary,
          unselectedItemColor: AppColors.textHint,
          showUnselectedLabels: true,

          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),

          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),

          onTap: (index) {
            if (index == 1 && _currentIndex == 1) {
              _learnNavigatorKey.currentState
                  ?.popUntil((route) => route.isFirst);
            }

            setState(() {
              _currentIndex = index;
            });
          },

          items: [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined),
              activeIcon: Icon(Icons.home),
              label: AppStrings.of(context)('home'),
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.school_outlined),
              activeIcon: Icon(Icons.school),
              label: AppStrings.of(context)('learn'),
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.sports_esports_outlined),
              activeIcon: Icon(Icons.sports_esports),
              label: AppStrings.of(context)('games'),
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              activeIcon: Icon(Icons.person),
              label: AppStrings.of(context)('profile'),
            ),
          ],
        ),
      ),
    );
  }
}
