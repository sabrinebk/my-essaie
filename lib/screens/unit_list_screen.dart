
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_dimensions.dart';
import '../models/unit_model.dart';
import '../services/firestore_service.dart';
import '../widgets/unit_card.dart';
import 'unit_details_screen.dart';
import 'level_quiz_screen.dart';

class UnitListScreen extends StatefulWidget {
  final String levelId;
  final String levelName;

  const UnitListScreen({
    super.key,
    required this.levelId,
    required this.levelName,
  });

  @override
  State<UnitListScreen> createState() => _UnitListScreenState();
}

class _UnitListScreenState extends State<UnitListScreen> {
  final FirestoreService _firestoreService = FirestoreService();

  late Future<List<UnitModel>> _unitsFuture;

  @override
  void initState() {
    super.initState();
    _loadUnits();
  }

  void _loadUnits() {
    _unitsFuture = _firestoreService.getUnits(widget.levelId);
  }

  Future<void> _refreshUnits() async {
    setState(() {
      _loadUnits();
    });

    await _unitsFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refreshUnits,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: FutureBuilder<List<UnitModel>>(
              future: _unitsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const SizedBox(
                    height: 300,
                    child: Center(
                      child: CircularProgressIndicator(
                        color: AppColors.primary,
                      ),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return SizedBox(
                    height: 300,
                    child: Center(
                      child: Text(
                        'Erreur : ${snapshot.error}',
                        style: const TextStyle(
                          color: AppColors.error,
                        ),
                      ),
                    ),
                  );
                }

                final units = snapshot.data ?? [];
                final totalUnits = units.length;

                final allUnitsCompleted = units.isNotEmpty && units.every((unit) => unit.isCompleted);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(
                            Icons.arrow_back_ios_new,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            widget.levelName,
                            style: AppTextStyles.h1,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.primaryLight,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.borderRadius,
                            ),
                          ),
                          child: Text(
                            '$totalUnits\nUnités',
                            textAlign: TextAlign.center,
                            style: AppTextStyles.label.copyWith(
                              color: AppColors.primary,
                              fontSize: 12,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: AppDimensions.spaceL),

                    if (allUnitsCompleted) ...[
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          icon: const Icon(Icons.quiz_outlined),
                          label: const Text('Passer le quiz final du niveau'),
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => LevelQuizScreen(
                                  levelId: widget.levelId,
                                  levelName: widget.levelName,
                                ),
                              ),
                            );
                            if (mounted) setState(_loadUnits);
                          },
                        ),
                      ),
                      const SizedBox(height: AppDimensions.spaceL),
                    ],
                    if (units.isEmpty)
                      const Center(
                        child: Text(
                          'Aucune unité pour ce niveau.',
                          style: AppTextStyles.body,
                        ),
                      )
                    else
                      ...units.map((unit) {
                        final bool isLocked = unit.isLocked;

                        return UnitCard(
                          unitNumber: 'UNITÉ ${unit.order}',
                          title: unit.title,
                          subtitle: unit.description,
                          status: isLocked
                              ? UnitStatus.locked
                              : unit.isCompleted
                                  ? UnitStatus.completed
                                  : UnitStatus.current,
                          buttonLabel:
                              'Commencer l’Unité ${unit.order}',
                          onContinue: isLocked
                              ? null
                              : () async {
                                  await Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => UnitDetailsScreen(
                                        unitTitle: unit.title,
                                        unitNumber:
                                            'Unité ${unit.order} de $totalUnits',
                                        unitId: unit.id,
                                        levelId: widget.levelId,
                                        levelName: widget.levelName,
                                      ),
                                    ),
                                  );
                                  if (mounted) setState(_loadUnits);
                                },
                        );
                      }),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
