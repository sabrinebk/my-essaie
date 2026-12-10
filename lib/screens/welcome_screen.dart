import 'dart:async';
import 'dart:math';
import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';
import '../widgets/app_button.dart';
import 'login_screen.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  final PageController _pageController = PageController();
  Timer? _autoAdvanceTimer;
  int _currentPage = 0;

  final List<Map<String, dynamic>> _onboardingData = [
    {
      'title': 'Apprends.\nJoue.\nProgresse.',
      'subtitle': 'Des leçons courtes, exercices ludiques et vrais progrès — conçus pour s\'intégrer à votre quotidien.',
      'image': 'assets/images/fox_welcome_loop.webp',
      'badge': 'APPRENDRE AVEC FluIngua',
      'icon': Icons.settings_suggest,
    },
    {
      'title': 'Lis, écoute\net maîtrise.',
      'subtitle': 'Enrichis ton vocabulaire, maîtrise la grammaire et perfectionne ton accent avec des leçons immersives.',
      'image': 'assets/images/welcome_page_2.webp',
      'badge': 'APPRENDS À TON RYTHME',
      'icon': Icons.menu_book,
    },
    {
      'title': 'Apprends en\nt\'amusant.',
      'subtitle': 'Des mini-jeux pour réviser, des séries à maintenir et de l\'XP à gagner. Deviens bilingue sans t\'en rendre compte.',
      'image': 'assets/images/welcome_page_3.webp',
      'badge': 'JOUE & PROGRESSE',
      'icon': Icons.sports_esports,
    },
  ];

  @override
  void initState() {
    super.initState();
    _scheduleAutoAdvance();
  }

  void _scheduleAutoAdvance() {
    _autoAdvanceTimer?.cancel();
    _autoAdvanceTimer = Timer(const Duration(seconds: 5), _advanceAutomatically);
  }

  void _advanceAutomatically() {
    if (!mounted) return;
    if (_currentPage < _onboardingData.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    } else {
      _openLogin();
    }
  }

  void _openLogin() {
    _autoAdvanceTimer?.cancel();
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _autoAdvanceTimer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    _autoAdvanceTimer?.cancel();
    if (_currentPage == _onboardingData.length - 1) {
      _openLogin();
    } else {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    }
  }

  void _previousPage() {
    _pageController.previousPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });
                  _scheduleAutoAdvance();
                },
                itemCount: _onboardingData.length,
                itemBuilder: (context, index) {
                  final data = _onboardingData[index];
                  return _buildPage(
                    title: data['title'],
                    subtitle: data['subtitle'],
                    image: data['image'],
                    badge: data['badge'],
                    icon: data['icon'],
                    isFirstPage: index == 0,
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.padding,
                vertical: 30,
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      _onboardingData.length,
                      (index) => _buildDot(index),
                    ),
                  ),
                  const SizedBox(height: 32),
                  Row(
                    children: [
                      if (_currentPage > 0) ...[
                        Expanded(
                          flex: 1,
                          child: SizedBox(
                            height: AppDimensions.buttonHeight,
                            child: OutlinedButton(
                              onPressed: _previousPage,
                              style: OutlinedButton.styleFrom(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(AppDimensions.buttonBorderRadius),
                                ),
                                side: const BorderSide(color: AppColors.primary, width: 2),
                              ),
                              child: const Icon(Icons.arrow_back, color: AppColors.primary),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                      ],
                      Expanded(
                        flex: 3,
                        child: AppButton(
                          text: _currentPage == _onboardingData.length - 1
                              ? 'Commencer'
                              : 'Suivant',
                          trailingIcon: Icons.arrow_forward,
                          onPressed: _nextPage,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage({
    required String title,
    required String subtitle,
    required String image,
    required String badge,
    required IconData icon,
    required bool isFirstPage,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimensions.padding,
                vertical: 20,
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  SizedBox(
                    height: 300,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CustomPaint(
                          size: const Size(280, 280),
                          painter: DashedCirclePainter(
                            color: AppColors.primary.withValues(alpha: 0.4),
                            dashSpace: 6,
                          ),
                        ),
                        CustomPaint(
                          size: const Size(200, 200),
                          painter: DashedCirclePainter(
                            color: AppColors.primary.withValues(alpha: 0.2),
                            dashSpace: 4,
                          ),
                        ),
                        Container(
                          width: 160,
                          height: 160,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                        ),
                        Image.asset(
                          image,
                          width: 170,
                          height: 170,
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stackTrace) {
                            return Icon(icon, size: 80, color: AppColors.primary);
                          },
                        ),
                        if (isFirstPage) ...[
                          Positioned(top: 30, left: 10, child: _buildFloatingPill('Nice', -0.1, AppColors.textSecondary)),
                          Positioned(bottom: 60, right: 0, child: _buildFloatingPill('Hello!', 0.1, AppColors.primary)),
                          Positioned(top: 40, right: 40, child: _buildDotDecoration(AppColors.secondaryText, 16)),
                          Positioned(bottom: 80, left: 30, child: _buildDotDecoration(AppColors.primary, 14)),
                        ]
                      ],
                    ),
                  ),
                  Column(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primaryLight,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(icon, color: AppColors.primary, size: 16),
                            const SizedBox(width: 8),
                            Text(
                              badge,
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      Text(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.w900,
                          height: 1.2,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySecondary.copyWith(
                          fontSize: 15,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDot(int index) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.symmetric(horizontal: 4),
      height: 8,
      width: _currentPage == index ? 24 : 8,
      decoration: BoxDecoration(
        color: _currentPage == index ? AppColors.primary : AppColors.border,
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  Widget _buildFloatingPill(String text, double angle, Color textColor) {
    return Transform.rotate(
      angle: angle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Text(
          text,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _buildDotDecoration(Color color, double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
      ),
    );
  }
}

class DashedCirclePainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  final double dashSpace;

  DashedCirclePainter({
    required this.color,
    this.strokeWidth = 2.0,
    this.dashSpace = 5.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;

    final double radius = size.width / 2;
    final double dashWidth = (2 * pi * radius) / 40;
    final double dashAngle = (dashWidth / radius) * (180 / pi);

    for (double i = 0; i < 360; i += (dashAngle + dashSpace)) {
      canvas.drawArc(
        Rect.fromCircle(center: Offset(radius, radius), radius: radius),
        i * (pi / 180),
        dashAngle * (pi / 180),
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}