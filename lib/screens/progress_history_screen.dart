import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class ProgressHistoryScreen extends StatelessWidget {
  const ProgressHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) {
      return const Scaffold(body: Center(child: Text('Connecte-toi pour consulter ta progression.')));
    }

    final userRef = FirebaseFirestore.instance.collection('users').doc(uid);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mon suivi pédagogique')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: userRef.snapshots(),
        builder: (context, profileSnapshot) {
          final profile = profileSnapshot.data?.data() ?? <String, dynamic>{};
          final completedModules = (profile['completedModules'] as List? ?? []).length;
          final completedUnits = (profile['completedUnits'] as List? ?? []).length;
          final completedQuizzes = (profile['completedLevelQuizzes'] as List? ?? []).length;
          final todayMinutes = (profile['todayMinutes'] as num?)?.toInt() ?? 0;

          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const Text('Vue d’ensemble', style: AppTextStyles.h2),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _Metric(label: 'Modules validés', value: '$completedModules'),
                  _Metric(label: 'Unités terminées', value: '$completedUnits'),
                  _Metric(label: 'Quiz de niveau', value: '$completedQuizzes'),
                  _Metric(label: 'Aujourd’hui', value: '$todayMinutes min'),
                ],
              ),
              const SizedBox(height: 28),
              const Text('Temps d’apprentissage quotidien', style: AppTextStyles.h2),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: userRef.collection('dailyStudy')
                    .orderBy('date', descending: true).limit(14).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Text('Historique indisponible : ${snapshot.error}');
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final days = snapshot.data!.docs;
                  if (days.isEmpty) return const Text('Aucune session enregistrée pour le moment.');
                  return Column(
                    children: days.map((doc) {
                      final seconds = (doc.data()['seconds'] as num?)?.toInt() ?? 0;
                      final minutes = (seconds / 60).round();
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.calendar_today_outlined, color: AppColors.primary),
                        title: Text(doc.id),
                        trailing: Text('$minutes min', style: AppTextStyles.label),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              const Text('Historique des évaluations par module', style: AppTextStyles.h2),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: userRef.collection('moduleAttempts')
                    .orderBy('completedAt', descending: true).limit(50).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Text('Historique indisponible : ${snapshot.error}');
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final attempts = snapshot.data!.docs;
                  if (attempts.isEmpty) return const Text('Tes résultats apparaîtront ici après tes premières leçons.');
                  return Column(
                    children: attempts.map((doc) {
                      final data = doc.data();
                      final percentage = (data['percentage'] as num?)?.toInt() ?? 0;
                      final passed = data['passed'] == true;
                      final duration = (data['durationSeconds'] as num?)?.toInt() ?? 0;
                      final level = data['level']?.toString() ?? '';
                      final unit = data['unitId']?.toString() ?? '';
                      final module = data['moduleTitle']?.toString() ?? data['moduleId']?.toString() ?? '';
                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        child: ListTile(
                          leading: Icon(
                            passed ? Icons.check_circle : Icons.refresh,
                            color: passed ? AppColors.success : AppColors.primary,
                          ),
                          title: Text('$level • $unit'),
                          isThreeLine: true,
                          subtitle: Text('$module\n${data['score'] ?? 0}/${data['total'] ?? 0} bonnes réponses • ${duration ~/ 60} min ${duration % 60} s'),
                          trailing: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('$percentage%', style: AppTextStyles.h2.copyWith(
                                color: passed ? AppColors.success : AppColors.textPrimary,
                              )),
                              Text(passed ? 'Validé' : 'À revoir', style: AppTextStyles.bodySecondary),
                            ],
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),
              const SizedBox(height: 24),
              const Text('Historique des quiz de niveau', style: AppTextStyles.h2),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: userRef.collection('levelQuizAttempts')
                    .orderBy('completedAt', descending: true).limit(30).snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) return Text('Historique indisponible : ${snapshot.error}');
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  final attempts = snapshot.data!.docs;
                  if (attempts.isEmpty) return const Text('Aucun quiz de niveau effectué.');
                  return Column(
                    children: attempts.map((doc) {
                      final data = doc.data();
                      final passed = data['passed'] == true;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(passed ? Icons.emoji_events : Icons.assignment_outlined,
                            color: passed ? AppColors.success : AppColors.textSecondary),
                        title: Text('Quiz ${data['level'] ?? ''}'),
                        subtitle: Text('${data['score'] ?? 0}/${data['total'] ?? 0} réponses correctes'),
                        trailing: Text('${data['percentage'] ?? 0}%',
                            style: AppTextStyles.h2.copyWith(
                              color: passed ? AppColors.success : AppColors.textPrimary,
                            )),
                      );
                    }).toList(),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String label;
  final String value;
  const _Metric({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Container(
    width: 145,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: AppTextStyles.h2.copyWith(color: AppColors.primary)),
        const SizedBox(height: 4),
        Text(label, style: AppTextStyles.bodySecondary),
      ],
    ),
  );
}
