
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/firestore_service.dart';
import '../models/module_model.dart';
import '../widgets/module_card.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

import 'listening_screen.dart';
import 'grammar_screen.dart';
import 'vocabulary_screen.dart';
import 'shadowing_screen.dart';

class UnitDetailsScreen extends StatefulWidget {
  final String unitTitle;
  final String unitNumber;
  final String unitId;
  final String levelId;
  final String levelName;
  final String? initialModuleId;

  const UnitDetailsScreen({
    super.key,
    required this.unitTitle,
    required this.unitNumber,
    required this.unitId,
    required this.levelId,
    required this.levelName,
    this.initialModuleId,
  });

  @override
  State<UnitDetailsScreen> createState() => _UnitDetailsScreenState();
}

class _UnitDetailsScreenState extends State<UnitDetailsScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  late Future<List<ModuleModel>> _modulesFuture;
  bool _initialModuleLaunchScheduled = false;

  @override
  void initState() {
    super.initState();
    _loadModules();
    _prefetchUnit();
  }

  Future<void> _prefetchUnit() async {
    try {
      await ApiService.instance.prefetchUnit(
        level: widget.levelId,
        unitId: widget.unitId,
      );
      if (mounted) {
        setState(_loadModules);
      }
    } catch (_) {
      // Prefetch is an optimization: opening a module still triggers its own job.
    }
  }

  void _loadModules() {
    _modulesFuture = _firestoreService.getModules(
      widget.levelId,
      widget.unitId,
    );
  }

  String _normalizeType(String type) {
    return type.trim().toLowerCase();
  }

  Future<void> _openModule(ModuleModel module) async {
    final type = _normalizeType(module.type);

    if (module.isLocked) return;

    try {
      if (type == 'listening') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ListeningScreen(
              levelId: widget.levelId,
              unitId: widget.unitId,
              moduleId: module.id,
              moduleTitle: module.title,
              topic: module.title,
            ),
          ),
        );

        if (!mounted) return;

        setState(() {
          _loadModules();
        });

        return;
      }

      if (type == 'vocabulary') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VocabularyScreen(
              levelId: widget.levelId,
              unitId: widget.unitId,
              moduleId: module.id,
              moduleTitle: module.title,
            ),
          ),
        );

        if (!mounted) return;

        setState(() {
          _loadModules();
        });

        return;
      }

      if (type == 'shadowing' || type == 'speaking') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ShadowingScreen(
              texts: const [],
              title: module.title,
              levelId: widget.levelId,
              unitId: widget.unitId,
              moduleId: module.id,
              topic: module.title,
            ),
          ),
        );

        if (!mounted) return;
        setState(_loadModules);
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => GrammarScreen(
            levelId: widget.levelId,
            unitId: widget.unitId,
            moduleId: module.id,
            moduleTitle: module.title,
            topic: module.title,
          ),
        ),
      );

      if (!mounted) return;

      setState(() {
        _loadModules();
      });
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Impossible d’ouvrir le module : $e'),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: FutureBuilder<List<ModuleModel>>(
          future: _modulesFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primary,
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text(
                    'Erreur : ${snapshot.error}',
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              );
            }

            final modules = snapshot.data ?? [];

            if (!_initialModuleLaunchScheduled && widget.initialModuleId != null) {
              final target = modules.where(
                (item) => item.id == widget.initialModuleId && !item.isLocked,
              );
              if (target.isNotEmpty) {
                _initialModuleLaunchScheduled = true;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) _openModule(target.first);
                });
              }
            }

            final currentIndex = modules.indexWhere(
              (item) => !item.isLocked && !item.isCompleted,
            );

            return SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: const Icon(
                          Icons.arrow_back_ios_new,
                          size: 18,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          widget.levelName,
                          style: AppTextStyles.h1.copyWith(fontSize: 24),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.unitNumber,
                          style: AppTextStyles.label.copyWith(
                            color: AppColors.primary,
                            fontSize: 10,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          widget.unitTitle,
                          style: AppTextStyles.h2.copyWith(fontSize: 20),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Maîtrisez les bases de cette unité.',
                          style: AppTextStyles.bodySecondary.copyWith(
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  Text(
                    'Modules de l\'Unité',
                    style: AppTextStyles.h2.copyWith(fontSize: 18),
                  ),

                  const SizedBox(height: 16),

                  if (modules.isEmpty)
                    const Center(
                      child: Text('Aucun module pour le moment.'),
                    )
                  else
                    Column(
                      children: modules.asMap().entries.map((entry) {
                        final index = entry.key;
                        final currentModule = entry.value;

                        final isLocked = currentModule.isLocked;
                        final isCurrent =
                            !isLocked && index == currentIndex;

                        final isCompleted = currentModule.isCompleted;

                        return ModuleCard(
                          module: currentModule,
                          index: index,
                          isCompleted: isCompleted,
                          isCurrent: isCurrent,
                          isLocked: isLocked,
                          canStart: !isLocked,
                          onStart: () => _openModule(currentModule),
                        );
                      }).toList(),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
