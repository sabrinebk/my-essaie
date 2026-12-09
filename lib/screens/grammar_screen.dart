import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

class GrammarScreen extends StatefulWidget {
  final String levelId, unitId, moduleId, moduleTitle, topic;
  const GrammarScreen({
    super.key,
    required this.levelId,
    required this.unitId,
    required this.moduleId,
    required this.moduleTitle,
    required this.topic,
  });

  @override
  State<GrammarScreen> createState() => _GrammarScreenState();
}

class _GrammarScreenState extends State<GrammarScreen> {
  bool _isLoading = true;
  String? _error;
  Map<String, dynamic>? _content;

  @override
  void initState() {
    super.initState();
    _loadOrGenerate();
  }

  Future<void> _loadOrGenerate() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .collection('modules')
          .doc(widget.moduleId)
          .get();

      if (doc.data()?['content'] != null) {
        setState(() {
          _content = doc.data()!['content'];
          _isLoading = false;
        });
        return;
      }

      final generated = await ApiService.instance.generateLesson(
        level: widget.levelId,
        unitId: widget.unitId,
        moduleId: widget.moduleId,
        moduleType: 'grammar',
        topic: widget.topic,
      );

      await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .collection('modules')
          .doc(widget.moduleId)
          .update({'content': generated});

      setState(() {
        _content = generated;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircularProgressIndicator(color: AppColors.primary),
              SizedBox(height: 20),
              Text('L\'IA prépare ta leçon...',
                  style: AppTextStyles.bodySecondary),
            ],
          ),
        ),
      );
    }

    if (_error != null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.moduleTitle)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Erreur : $_error',
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.error)),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.moduleTitle),
        backgroundColor: AppColors.background,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_content!['rule_title'] ?? 'Règle', style: AppTextStyles.h2),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(_content!['explanation'] ?? '',
                  style: AppTextStyles.body),
            ),
            const SizedBox(height: 24),
            Text('Exercices', style: AppTextStyles.h2.copyWith(fontSize: 18)),
            const SizedBox(height: 12),
            ...((_content!['exercises'] as List?) ?? []).map((ex) {
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(ex['question'] ?? '', style: AppTextStyles.label),
                    const SizedBox(height: 8),
                    Text('Réponse : ${ex['answer'] ?? ''}',
                        style: AppTextStyles.bodySecondary
                            .copyWith(color: AppColors.success)),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}