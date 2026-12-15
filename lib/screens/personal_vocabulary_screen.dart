import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../services/personal_vocabulary_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_dimensions.dart';
import '../theme/app_text_styles.dart';

class PersonalVocabularyScreen extends StatefulWidget {
  const PersonalVocabularyScreen({super.key});

  @override
  State<PersonalVocabularyScreen> createState() => _PersonalVocabularyScreenState();
}

class _PersonalVocabularyScreenState extends State<PersonalVocabularyScreen> {
  final _store = PersonalVocabularyDatabase.instance;
  final _search = TextEditingController();
  List<Map<String, Object?>> _words = [];
  bool _loading = true;
  String? _error;

  String? get _uid => FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final uid = _uid;
    if (uid == null) {
      setState(() { _loading = false; _error = 'Connecte-toi pour accéder à ton carnet.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final result = await _store.getWords(uid, search: _search.text);
      if (!mounted) return;
      setState(() { _words = result; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = 'Chargement impossible : $e'; _loading = false; });
    }
  }

  Future<void> _edit({Map<String, Object?>? item}) async {
    final uid = _uid;
    if (uid == null) return;
    final word = TextEditingController(text: item?['word']?.toString() ?? '');
    final translation = TextEditingController(text: item?['translation']?.toString() ?? '');
    final example = TextEditingController(text: item?['example']?.toString() ?? '');
    final key = GlobalKey<FormState>();

    final save = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(item == null ? 'Ajouter un mot' : 'Modifier le mot'),
        content: Form(
          key: key,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextFormField(
                controller: word,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Mot en anglais *'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Saisis le mot.' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: translation,
                decoration: const InputDecoration(labelText: 'Traduction *'),
                validator: (v) => v == null || v.trim().isEmpty ? 'Saisis la traduction.' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: example,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Exemple (facultatif)'),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            onPressed: () { if (key.currentState!.validate()) Navigator.pop(ctx, true); },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );

    if (save == true) {
      try {
        final id = (item?['id'] as num?)?.toInt();
        if (id == null) {
          await _store.addWord(uid: uid, word: word.text, translation: translation.text, example: example.text);
        } else {
          await _store.updateWord(id: id, uid: uid, word: word.text, translation: translation.text, example: example.text);
        }
        await _load();
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(id == null ? 'Mot ajouté.' : 'Mot modifié.')),
        );
      } catch (e) {
        if (mounted) {
          final duplicate = e.toString().toLowerCase().contains('unique');
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(duplicate ? 'Ce mot existe déjà dans ton carnet.' : 'Enregistrement impossible : $e'),
          ));
        }
      }
    }
    word.dispose();
    translation.dispose();
    example.dispose();
  }

  Future<void> _delete(Map<String, Object?> item) async {
    final uid = _uid;
    final id = (item['id'] as num?)?.toInt();
    if (uid == null || id == null) return;
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer ce mot ?'),
        content: Text('« ${item['word']} » sera supprimé de ton carnet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (yes == true) {
      await _store.deleteWord(id: id, uid: uid);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Mon vocabulaire')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter un mot'),
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
      ),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(AppDimensions.padding),
            child: TextField(
              controller: _search,
              onChanged: (_) => _load(),
              decoration: InputDecoration(
                hintText: 'Rechercher un mot ou une traduction',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _search.text.isEmpty ? null : IconButton(
                  onPressed: () { _search.clear(); _load(); },
                  icon: const Icon(Icons.close),
                ),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Text(_error!, textAlign: TextAlign.center),
                      ))
                    : _words.isEmpty
                        ? Center(child: Padding(
                            padding: const EdgeInsets.all(28),
                            child: Column(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.menu_book_rounded, size: 58, color: AppColors.primary),
                              const SizedBox(height: 12),
                              Text(
                                _search.text.isEmpty ? 'Ton carnet est vide.' : 'Aucun résultat.',
                                style: AppTextStyles.h2,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _search.text.isEmpty
                                    ? 'Ajoute tes mots anglais et leurs traductions pour les retrouver facilement.'
                                    : 'Essaie un autre mot ou une autre traduction.',
                                textAlign: TextAlign.center,
                                style: AppTextStyles.bodySecondary,
                              ),
                              if (_search.text.isEmpty) ...[
                                const SizedBox(height: 16),
                                FilledButton.icon(
                                  onPressed: () => _edit(),
                                  icon: const Icon(Icons.add),
                                  label: const Text('Ajouter mon premier mot'),
                                ),
                              ],
                            ]),
                          ))
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                            itemCount: _words.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 8),
                            itemBuilder: (context, index) {
                              final item = _words[index];
                              final example = item['example']?.toString() ?? '';
                              return Card(
                                color: AppColors.surface,
                                child: ListTile(
                                  leading: const CircleAvatar(
                                    backgroundColor: AppColors.primaryLight,
                                    child: Icon(Icons.translate, color: AppColors.primary),
                                  ),
                                  title: Text(item['word']?.toString() ?? '', style: AppTextStyles.label),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 5),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(item['translation']?.toString() ?? '', style: AppTextStyles.body.copyWith(color: AppColors.primary)),
                                        if (example.isNotEmpty) ...[
                                          const SizedBox(height: 4),
                                          Text(example, style: AppTextStyles.bodySecondary),
                                        ],
                                      ],
                                    ),
                                  ),
                                  trailing: PopupMenuButton<String>(
                                    onSelected: (choice) {
                                      if (choice == 'edit') _edit(item: item);
                                      if (choice == 'delete') _delete(item);
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(value: 'edit', child: Text('Modifier')),
                                      PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
          ),
        ]),
      ),
    );
  }
}
