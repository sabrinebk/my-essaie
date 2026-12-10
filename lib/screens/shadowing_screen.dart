import 'package:material_ui/material_ui.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../core/constants.dart';
import '../data/genres.dart';
import '../data/learning_units.dart';
import '../models/learning.dart';
import '../services/api_service.dart';
import '../services/audio_service.dart';
import '../services/firestore_service.dart';
import '../services/shadowing_evaluator.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';

enum _Phase { idle, listening, analyzing, result }

enum _Engine { device, server }

/// Voice Shadowing : écoute → répète → mots VERTS (corrects) et ROUGES (à corriger).
class ShadowingScreen extends StatefulWidget {
  final List<ShadowText> texts;
  final Set<String> doneIds;
  final String title;
  final String? levelId;
  final String? unitId;
  final String? moduleId;
  final String? topic;
  const ShadowingScreen({
    super.key,
    this.texts = const [],
    this.doneIds = const {},
    this.title = 'Voice Shadowing',
    this.levelId,
    this.unitId,
    this.moduleId,
    this.topic,
  });

  @override
  State<ShadowingScreen> createState() => _ShadowingScreenState();
}

class _ShadowingScreenState extends State<ShadowingScreen> {
  static const _green = Color(0xFF2E9E4F);
  static const _red = Color(0xFFE03131);

  final _stt = stt.SpeechToText();
  late final Set<String> _done = {...widget.doneIds};
  final DateTime _start = DateTime.now();
  final List<int> _scores = [];
  List<ShadowText> _texts = [];
  String _lessonExplanation = '';
  List<Map<String, dynamic>> _lessonExamples = [];
  bool _loadingTexts = false;
  String? _loadError;

  // Sans backend : reconnaissance vocale de l'appareil. Avec backend : Whisper (au choix).
  _Engine _engine = kApiConfigured ? _Engine.server : _Engine.device;
  _Phase _phase = _Phase.idle;
  int _i = 0;
  bool _sttReady = false;
  bool _finishing = false;
  String _lastWords = '';
  String _live = '';
  String? _error;
  ShadowingResult? _result;

  ShadowText get _t => _texts[_i];

  @override
  void initState() {
    super.initState();
    _texts = List<ShadowText>.from(widget.texts);
    if (_texts.isEmpty &&
        widget.levelId != null && widget.unitId != null &&
        widget.moduleId != null && widget.topic != null) {
      _loadGeneratedTexts();
    }
  }

  Future<void> _loadGeneratedTexts() async {
    setState(() {
      _loadingTexts = true;
      _loadError = null;
    });
    try {
      Map<String, dynamic>? content;
      try {
        content = await ApiService.instance.generateLesson(
          level: widget.levelId!,
          unitId: widget.unitId!,
          moduleId: widget.moduleId!,
          moduleType: 'speaking',
          topic: widget.topic!,
        );
      } catch (apiError) {
        debugPrint('Shadowing API unavailable; trying Firestore cache: $apiError');
      }

      // Firestore cache is the first fallback when the API cannot be reached.
      if (content == null || content['texts'] is! List) {
        try {
          final snapshot = await FirebaseFirestore.instance
              .collection('levels')
              .doc(widget.levelId)
              .collection('units')
              .doc(widget.unitId)
              .collection('modules')
              .doc(widget.moduleId)
              .get();
          final rawContent = snapshot.data()?['content'];
          if (rawContent is Map) {
            content = Map<String, dynamic>.from(rawContent);
          }
        } catch (error) {
          debugPrint('Shadowing Firestore cache unavailable: $error');
        }
      }

      final rawExplanation = content?['explanation']?.toString().trim() ?? '';
      final rawExamples = content?['examples'];
      var lessonExamples = rawExamples is List
          ? rawExamples.whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList()
          : <Map<String, dynamic>>[];

      final generated = <ShadowText>[];
      final raw = content?['texts'];
      if (raw is List) {
        for (var i = 0; i < raw.length; i++) {
          final item = raw[i];
          if (item is! Map) continue;
          final text = item['text']?.toString().trim() ?? '';
          if (text.isEmpty) continue;
          generated.add(ShadowText(
            id: '${widget.unitId}-${widget.moduleId}-s${i + 1}',
            unitId: widget.unitId!,
            level: widget.levelId!,
            genre: 'school',
            title: item['title']?.toString() ?? 'Phrase ${i + 1}',
            text: text,
          ));
        }
      }

      // Final offline fallback: reuse the 50 original phrases recovered from
      // dev-meriem's local A1-C1 curriculum, matched by level and unit order.
      if (generated.isEmpty) {
        final localUnit = await _findLocalUnit();
        if (localUnit != null) {
          final seeds = localUnit.shadowing;
          for (var i = 0; i < seeds.length; i++) {
            final seed = seeds[i];
            generated.add(ShadowText(
              id: '${widget.unitId}-${widget.moduleId}-local${i + 1}',
              unitId: widget.unitId!,
              level: widget.levelId!,
              genre: seed.genre,
              title: seed.title,
              text: seed.text,
            ));
          }
          if (lessonExamples.isEmpty) {
            lessonExamples = localUnit.passageSentences.take(3).map((sentence) => {
              'sentence': sentence,
              'translation': '',
              'explanation': 'Exemple de phrase tiré du thème de cette unité.',
            }).toList();
          }
        }
      }

      if (generated.isEmpty) {
        throw Exception('Le contenu de shadowing est indisponible pour cette unité.');
      }
      if (!mounted) return;
      setState(() {
        _texts = generated;
        _lessonExplanation = rawExplanation.isNotEmpty
            ? rawExplanation
            : 'Écoute chaque phrase, observe sa structure et répète-la à voix haute. '
                'Tu peux écouter la version normale ou ralentie, puis vérifier ta prononciation.';
        _lessonExamples = lessonExamples;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _loadError = error.toString());
    } finally {
      if (mounted) setState(() => _loadingTexts = false);
    }
  }

  Future<LearningUnit?> _findLocalUnit() async {
    final level = widget.levelId!.trim().toUpperCase();
    final unitId = widget.unitId!.trim().toLowerCase();
    final levelUnits = unitsForLevel(level);
    if (levelUnits.isEmpty) return null;

    // Prefer the numeric suffix of Firestore IDs such as A1_U1 or unit_2.
    final matches = RegExp(r'\d+').allMatches(unitId).toList();
    if (matches.isNotEmpty) {
      final number = int.tryParse(matches.last.group(0)!);
      if (number != null && number >= 1 && number <= levelUnits.length) {
        return levelUnits[number - 1];
      }
    }

    // Firestore order is the canonical unit position within a CEFR level.
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .get();
      final order = snapshot.data()?['order'];
      if (order is num && order.toInt() >= 1 && order.toInt() <= levelUnits.length) {
        return levelUnits[order.toInt() - 1];
      }
    } catch (error) {
      debugPrint('Could not match local shadowing unit: $error');
    }

    return levelUnits.first;
  }

  @override
  void dispose() {
    _stt.cancel();
    AudioService.instance.stopPlayback();
    AudioService.instance.cancelRecording();
    FirestoreService.instance.addStudyTime(DateTime.now().difference(_start));
    super.dispose();
  }

  // ───────────────────────── Micro ─────────────────────────

  Future<void> _toggleMic() async {
    if (_phase == _Phase.analyzing) return;
    try {
      if (_phase == _Phase.listening) {
        _engine == _Engine.device ? await _finishDevice() : await _stopServer();
        return;
      }
      await AudioService.instance.stopPlayback();
      setState(() {
        _error = null;
        _result = null;
      });
      _engine == _Engine.device ? await _startDevice() : await _startServer();
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _error = _friendly(e);
        });
      }
    }
  }

  // Moteur 1 : reconnaissance vocale de l'appareil / du navigateur (aucun fichier, aucun plugin de dossier)
  Future<bool> _initStt() async {
    if (_sttReady) return true;
    _sttReady = await _stt.initialize(
      onError: (e) {
        if (_phase != _Phase.listening || _engine != _Engine.device) return;
        if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') {
          _finishDevice();
        } else {
          setState(() {
            _phase = _Phase.idle;
            _error = 'Micro indisponible (${e.errorMsg}). Autorise le micro puis réessaie.';
          });
        }
      },
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') &&
            _phase == _Phase.listening &&
            _engine == _Engine.device) {
          _finishDevice();
        }
      },
    );
    return _sttReady;
  }

  Future<void> _startDevice() async {
    if (!await _initStt()) {
      setState(() => _error =
      'La reconnaissance vocale n\'est pas disponible ici. Utilise Chrome (Web), un téléphone Android/iOS, ou configure le serveur Whisper.');
      return;
    }
    String? locale;
    final locales = await _stt.locales();
    for (final l in locales) {
      final id = l.localeId.replaceAll('-', '_').toLowerCase();
      if (id == 'en_us') {
        locale = l.localeId;
        break;
      }
      if (locale == null && id.startsWith('en_')) locale = l.localeId;
    }
    _lastWords = '';
    _finishing = false;
    setState(() {
      _phase = _Phase.listening;
      _live = '';
    });
    await _stt.listen(
      onResult: (r) {
        _lastWords = r.recognizedWords;
        if (mounted) setState(() => _live = _lastWords);
        if (r.finalResult) _finishDevice();
      },
      listenOptions: stt.SpeechListenOptions(
        localeId: locale,
        listenFor: const Duration(seconds: 90),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
      ),
    );

  }

  Future<void> _finishDevice() async {
    if (_finishing) return;
    _finishing = true;
    await _stt.stop();
    _evaluate(_lastWords);
  }

  // Moteur 2 : enregistrement envoyé au backend (Whisper)
  Future<void> _startServer() async {
    await AudioService.instance.startRecording();
    setState(() {
      _phase = _Phase.listening;
      _live = '';
    });
  }

  Future<void> _stopServer() async {
    setState(() => _phase = _Phase.analyzing);
    final bytes = await AudioService.instance.stopRecording();
    if (bytes == null || bytes.isEmpty) throw Exception('Aucun son enregistré.');
    final res = await ApiService.instance.shadowing(bytes: bytes, referenceText: _t.text);
    _evaluate((res['transcript'] ?? '') as String);
  }

  // ───────────────────────── Évaluation ─────────────────────────

  void _evaluate(String transcript) {
    if (!mounted) return;
    if (transcript.trim().isEmpty) {
      setState(() {
        _phase = _Phase.idle;
        _error = "Je n'ai rien entendu. Parle plus près du micro et réessaie.";
      });
      return;
    }
    final r = ShadowingEvaluator.evaluate(_t.text, transcript);
    setState(() {
      _result = r;
      _phase = _Phase.result;
    });
    _scores.add(r.score);
    final fs = FirestoreService.instance;
    fs.updateSkill('pronunciation', r.score);
    if (r.score >= 70 && !_done.contains(_t.id)) {
      _done.add(_t.id);
      fs.markShadowingDone(_t.unitId, _t.id);
      fs.addXp(kXpPerCorrect);
    }
  }

  String _friendly(Object e) {
    final m = e.toString();
    if (m.contains('SocketException') || m.contains('Connection refused') || m.contains('ClientException')) {
      return "Impossible de joindre le serveur. Passe sur « Appareil » ou lance l'API.";
    }
    if (m.contains('TimeoutException')) return 'Le serveur met trop de temps à répondre.';
    if (m.contains('MissingPluginException')) {
      return 'Plugin non chargé : arrête l\'app puis relance-la (pas de hot reload).';
    }
    return m.replaceFirst('Exception: ', '');
  }

  void _next() {
    if (_i >= _texts.length - 1) {
      _showSummary();
      return;
    }
    setState(() {
      _i++;
      _result = null;
      _phase = _Phase.idle;
      _live = '';
      _error = null;
    });
  }

  Future<void> _showSummary() async {
    final avg = _scores.isEmpty ? 0 : (_scores.reduce((a, b) => a + b) / _scores.length).round();

    // Le module de shadowing est validé lorsque toutes les phrases ont
    // atteint le seuil de réussite individuel (70 %).
    if (_texts.isNotEmpty && _done.length == _texts.length &&
        widget.levelId != null && widget.unitId != null &&
        widget.moduleId != null) {
      try {
        await FirestoreService.instance.completeModule(
          levelId: widget.levelId!,
          unitId: widget.unitId!,
          moduleId: widget.moduleId!,
        );
      } catch (error) {
        debugPrint('SHADOWING: progression non enregistrée ($error)');
      }
    }

    if (!mounted) return;

    final duration = DateTime.now().difference(_start);
    final xpEarned = _scores.where((score) => score >= 70).length * kXpPerCorrect;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Leçon terminée !'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 56),
            const SizedBox(height: 12),
            Text('Score moyen : $avg %'),
            Text('Textes réussis : ${_done.length}/${_texts.length}'),
            Text('Temps passé : ${_formatDuration(duration)}'),
            Text('+$xpEarned XP'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Continuer')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0
        ? '$minutes min ${seconds.toString().padLeft(2, '0')} s'
        : '$seconds s';
  }

  // ───────────────────────── Affichage ─────────────────────────

  /// Texte de référence : mots verts (corrects) / rouges (faux ou oubliés) après l'évaluation.
  Widget _coloredText(String text, ShadowingResult? r) {
    final base = AppTextStyles.h2.copyWith(fontSize: 19, height: 1.5);
    if (r == null) return Text(text, style: base);
    final spans = ShadowingEvaluator.spans(text);
    final children = <InlineSpan>[];
    var pos = 0;
    for (var k = 0; k < spans.length; k++) {
      final s = spans[k];
      if (s.start > pos) children.add(TextSpan(text: text.substring(pos, s.start)));
      final ok = k < r.words.length && r.words[k].status == 'correct';
      children.add(TextSpan(
        text: text.substring(s.start, s.end),
        style: TextStyle(
          color: ok ? _green : _red,
          fontWeight: FontWeight.w800,
          decoration: ok ? null : TextDecoration.underline,
          decorationColor: _red,
        ),
      ));
      pos = s.end;
    }
    if (pos < text.length) children.add(TextSpan(text: text.substring(pos)));
    return RichText(text: TextSpan(style: base, children: children));
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingTexts) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_texts.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError ?? 'Aucune phrase disponible pour ce module.',
                    textAlign: TextAlign.center, style: AppTextStyles.body),
                const SizedBox(height: 16),
                if (widget.levelId != null && widget.unitId != null &&
                    widget.moduleId != null && widget.topic != null)
                  ElevatedButton(
                    onPressed: _loadGeneratedTexts,
                    child: const Text('Réessayer'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final g = genreOf(_t.genre);
    final listening = _phase == _Phase.listening;
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(
        title: Text('${widget.title}  ${_i + 1}/${_texts.length}'),
        backgroundColor: AppColors.warmBackground,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (_i + 1) / _texts.length,
                minHeight: 8,
                color: AppColors.primary,
                backgroundColor: AppColors.barBg,
              ),
            ),
            if (_lessonExplanation.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('1. Explication', style: AppTextStyles.h2.copyWith(fontSize: 17)),
                    const SizedBox(height: 8),
                    Text(_lessonExplanation, style: AppTextStyles.body),
                  ],
                ),
              ),
              if (_lessonExamples.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('2. Démonstration et exemples',
                    style: AppTextStyles.h2.copyWith(fontSize: 17)),
                const SizedBox(height: 8),
                for (final example in _lessonExamples)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(example['sentence']?.toString() ?? '',
                            style: AppTextStyles.label),
                        const SizedBox(height: 4),
                        if ((example['translation']?.toString() ?? '').trim().isNotEmpty)
                          Text(example['translation'].toString(),
                              style: AppTextStyles.bodySecondary),
                        if ((example['explanation']?.toString() ?? '').isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(example['explanation'].toString(),
                              style: AppTextStyles.body),
                        ],
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              Text('3. Entraînement oral', style: AppTextStyles.h2.copyWith(fontSize: 17)),
              const SizedBox(height: 8),
            ],

            // ── Carte « série » avec image
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [g.c1, g.c2]),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(g.icon, color: Colors.white, size: 15),
                        const SizedBox(width: 5),
                        Text(g.label,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Text('Épisode ${_i + 1}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    Text(_t.title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.15)),
                  ]),
                ),
                KeepColors(child: Image.asset(g.fox, width: 92, height: 92)),
              ]),
            ),
            const SizedBox(height: 14),

            // ── Texte à répéter
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _coloredText(_t.text, _result),
                if (_result != null) ...[
                  const SizedBox(height: 10),
                  const Row(children: [
                    Icon(Icons.circle, size: 10, color: _green),
                    SizedBox(width: 4),
                    Text('correct', style: TextStyle(fontSize: 12)),
                    SizedBox(width: 14),
                    Icon(Icons.circle, size: 10, color: _red),
                    SizedBox(width: 4),
                    Text('à corriger', style: TextStyle(fontSize: 12)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Écouter'),
                  onPressed: listening ? null : () => AudioService.instance.speakCached(_t.text),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.slow_motion_video),
                  label: const Text('Lent'),
                  onPressed: listening ? null : () => AudioService.instance.speakLocal(_t.text, slow: true),
                ),
              ),
            ]),

            if (kApiConfigured) ...[
              const SizedBox(height: 12),
              SegmentedButton<_Engine>(
                segments: const [
                  ButtonSegment(value: _Engine.device, label: Text('Appareil'), icon: Icon(Icons.phone_android)),
                  ButtonSegment(value: _Engine.server, label: Text('Whisper'), icon: Icon(Icons.cloud_outlined)),
                ],
                selected: {_engine},
                onSelectionChanged: (listening || _phase == _Phase.analyzing)
                    ? null
                    : (s) => setState(() => _engine = s.first),
              ),
            ],
            const SizedBox(height: 22),

            // ── Micro
            Center(
              child: _phase == _Phase.analyzing
                  ? const SizedBox(
                  width: 88, height: 88, child: CircularProgressIndicator(color: AppColors.primary))
                  : GestureDetector(
                onTap: _toggleMic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: EdgeInsets.all(listening ? 10 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: listening ? _red.withValues(alpha: 0.18) : Colors.transparent,
                  ),
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: listening ? _red : AppColors.primary,
                    child: Icon(listening ? Icons.stop : Icons.mic, color: Colors.white, size: 40),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                listening
                    ? 'Je t\'écoute… appuie pour terminer'
                    : (_phase == _Phase.analyzing
                    ? 'Analyse en cours…'
                    : (_result == null ? 'Appuie sur le micro et lis le texte' : 'Appuie pour réessayer')),
                style: AppTextStyles.bodySecondary,
              ),
            ),
            if (listening && _live.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
                child: Text('« $_live »', style: AppTextStyles.body.copyWith(fontStyle: FontStyle.italic)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySecondary.copyWith(color: _red)),
              ),

            if (_result != null) ...[const SizedBox(height: 20), _resultBlock(_result!)],
          ]),
        ),
      ),
    );
  }

  Widget _resultBlock(ShadowingResult r) {
    final color = r.score >= 70 ? _green : (r.score >= 50 ? Colors.orange : _red);
    final label = r.score >= 90
        ? 'Parfait !'
        : (r.score >= 70 ? 'Très bien !' : (r.score >= 50 ? 'Presque, encore un effort' : 'Réessaie, tu peux le faire'));
    final fox = r.score >= 90
        ? 'assets/images/welcome_page_3.webp'
        : (r.score >= 70 ? 'assets/images/welcome_page_2.webp' : 'assets/images/fox_welcome_loop.webp');
    final bad = r.words.where((w) => w.status != 'correct').toList();
    final last = _i >= _texts.length - 1;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: r.score / 100,
                strokeWidth: 9,
                color: color,
                backgroundColor: AppColors.barBg,
              ),
            ),
            Text('${r.score}%', style: AppTextStyles.h2.copyWith(color: color)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(child: Text(label, style: AppTextStyles.h2.copyWith(fontSize: 19, color: color))),
        KeepColors(child: Image.asset(fox, width: 72, height: 72)),
      ]),
      const SizedBox(height: 16),

      Text('Ce que tu as dit', style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: RichText(
          text: TextSpan(
            style: AppTextStyles.body.copyWith(height: 1.5),
            children: [
              for (final h in r.heard)
                TextSpan(
                  text: '${h.word} ',
                  style: TextStyle(color: h.ok ? _green : _red, fontWeight: FontWeight.w700),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),

      if (bad.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: AppColors.successLight, borderRadius: BorderRadius.circular(12)),
          child: const Text('Aucune erreur : tous les mots sont corrects 🎉',
              style: TextStyle(color: _green, fontWeight: FontWeight.w700)),
        )
      else ...[
        Text('À corriger  (touche un mot pour l\'écouter)',
            style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in bad)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => AudioService.instance.speakLocal(w.word, slow: true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _red.withValues(alpha: 0.5)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text.rich(TextSpan(children: [
                    if (w.status == 'missing')
                      const TextSpan(text: 'oublié  ', style: TextStyle(color: _red, fontStyle: FontStyle.italic))
                    else ...[
                      TextSpan(
                          text: w.heard ?? '',
                          style: const TextStyle(color: _red, decoration: TextDecoration.lineThrough)),
                      const TextSpan(text: '  →  '),
                    ],
                    TextSpan(text: w.word, style: const TextStyle(color: _green, fontWeight: FontWeight.w800)),
                  ])),
                  const SizedBox(width: 6),
                  const Icon(Icons.volume_up, size: 16, color: _green),
                ]),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
            onPressed: _toggleMic,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            icon: Icon(last ? Icons.flag : Icons.arrow_forward),
            label: Text(last ? 'Terminer' : 'Suivant'),
            onPressed: _next,
          ),
        ),
      ]),
    ]);
  }
}).firstMatch(unitId);
    if (match != null) {
      final number = int.tryParse(match.group(1)!);
      if (number != null && number >= 1 && number <= levelUnits.length) {
        return levelUnits[number - 1];
      }
    }

    // Firestore order is the canonical unit position within a CEFR level.
    try {
      final snapshot = await FirebaseFirestore.instance
          .collection('levels')
          .doc(widget.levelId)
          .collection('units')
          .doc(widget.unitId)
          .get();
      final order = snapshot.data()?['order'];
      if (order is num && order.toInt() >= 1 && order.toInt() <= levelUnits.length) {
        return levelUnits[order.toInt() - 1];
      }
    } catch (error) {
      debugPrint('Could not match local shadowing unit: $error');
    }

    return levelUnits.first;
  }

  @override
  void dispose() {
    _stt.cancel();
    AudioService.instance.stopPlayback();
    AudioService.instance.cancelRecording();
    FirestoreService.instance.addStudyTime(DateTime.now().difference(_start));
    super.dispose();
  }

  // ───────────────────────── Micro ─────────────────────────

  Future<void> _toggleMic() async {
    if (_phase == _Phase.analyzing) return;
    try {
      if (_phase == _Phase.listening) {
        _engine == _Engine.device ? await _finishDevice() : await _stopServer();
        return;
      }
      await AudioService.instance.stopPlayback();
      setState(() {
        _error = null;
        _result = null;
      });
      _engine == _Engine.device ? await _startDevice() : await _startServer();
    } catch (e) {
      if (mounted) {
        setState(() {
          _phase = _Phase.idle;
          _error = _friendly(e);
        });
      }
    }
  }

  // Moteur 1 : reconnaissance vocale de l'appareil / du navigateur (aucun fichier, aucun plugin de dossier)
  Future<bool> _initStt() async {
    if (_sttReady) return true;
    _sttReady = await _stt.initialize(
      onError: (e) {
        if (_phase != _Phase.listening || _engine != _Engine.device) return;
        if (e.errorMsg == 'error_no_match' || e.errorMsg == 'error_speech_timeout') {
          _finishDevice();
        } else {
          setState(() {
            _phase = _Phase.idle;
            _error = 'Micro indisponible (${e.errorMsg}). Autorise le micro puis réessaie.';
          });
        }
      },
      onStatus: (s) {
        if ((s == 'done' || s == 'notListening') &&
            _phase == _Phase.listening &&
            _engine == _Engine.device) {
          _finishDevice();
        }
      },
    );
    return _sttReady;
  }

  Future<void> _startDevice() async {
    if (!await _initStt()) {
      setState(() => _error =
      'La reconnaissance vocale n\'est pas disponible ici. Utilise Chrome (Web), un téléphone Android/iOS, ou configure le serveur Whisper.');
      return;
    }
    String? locale;
    final locales = await _stt.locales();
    for (final l in locales) {
      final id = l.localeId.replaceAll('-', '_').toLowerCase();
      if (id == 'en_us') {
        locale = l.localeId;
        break;
      }
      if (locale == null && id.startsWith('en_')) locale = l.localeId;
    }
    _lastWords = '';
    _finishing = false;
    setState(() {
      _phase = _Phase.listening;
      _live = '';
    });
    await _stt.listen(
      onResult: (r) {
        _lastWords = r.recognizedWords;
        if (mounted) setState(() => _live = _lastWords);
        if (r.finalResult) _finishDevice();
      },
      listenOptions: stt.SpeechListenOptions(
        localeId: locale,
        listenFor: const Duration(seconds: 90),
        pauseFor: const Duration(seconds: 6),
        partialResults: true,
        cancelOnError: true,
        listenMode: stt.ListenMode.dictation,
      ),
    );

  }

  Future<void> _finishDevice() async {
    if (_finishing) return;
    _finishing = true;
    await _stt.stop();
    _evaluate(_lastWords);
  }

  // Moteur 2 : enregistrement envoyé au backend (Whisper)
  Future<void> _startServer() async {
    await AudioService.instance.startRecording();
    setState(() {
      _phase = _Phase.listening;
      _live = '';
    });
  }

  Future<void> _stopServer() async {
    setState(() => _phase = _Phase.analyzing);
    final bytes = await AudioService.instance.stopRecording();
    if (bytes == null || bytes.isEmpty) throw Exception('Aucun son enregistré.');
    final res = await ApiService.instance.shadowing(bytes: bytes, referenceText: _t.text);
    _evaluate((res['transcript'] ?? '') as String);
  }

  // ───────────────────────── Évaluation ─────────────────────────

  void _evaluate(String transcript) {
    if (!mounted) return;
    if (transcript.trim().isEmpty) {
      setState(() {
        _phase = _Phase.idle;
        _error = "Je n'ai rien entendu. Parle plus près du micro et réessaie.";
      });
      return;
    }
    final r = ShadowingEvaluator.evaluate(_t.text, transcript);
    setState(() {
      _result = r;
      _phase = _Phase.result;
    });
    _scores.add(r.score);
    final fs = FirestoreService.instance;
    fs.updateSkill('pronunciation', r.score);
    if (r.score >= 70 && !_done.contains(_t.id)) {
      _done.add(_t.id);
      fs.markShadowingDone(_t.unitId, _t.id);
      fs.addXp(kXpPerCorrect);
    }
  }

  String _friendly(Object e) {
    final m = e.toString();
    if (m.contains('SocketException') || m.contains('Connection refused') || m.contains('ClientException')) {
      return "Impossible de joindre le serveur. Passe sur « Appareil » ou lance l'API.";
    }
    if (m.contains('TimeoutException')) return 'Le serveur met trop de temps à répondre.';
    if (m.contains('MissingPluginException')) {
      return 'Plugin non chargé : arrête l\'app puis relance-la (pas de hot reload).';
    }
    return m.replaceFirst('Exception: ', '');
  }

  void _next() {
    if (_i >= _texts.length - 1) {
      _showSummary();
      return;
    }
    setState(() {
      _i++;
      _result = null;
      _phase = _Phase.idle;
      _live = '';
      _error = null;
    });
  }

  Future<void> _showSummary() async {
    final avg = _scores.isEmpty ? 0 : (_scores.reduce((a, b) => a + b) / _scores.length).round();

    // Le module de shadowing est validé lorsque toutes les phrases ont
    // atteint le seuil de réussite individuel (70 %).
    if (_texts.isNotEmpty && _done.length == _texts.length &&
        widget.levelId != null && widget.unitId != null &&
        widget.moduleId != null) {
      try {
        await FirestoreService.instance.completeModule(
          levelId: widget.levelId!,
          unitId: widget.unitId!,
          moduleId: widget.moduleId!,
        );
      } catch (error) {
        debugPrint('SHADOWING: progression non enregistrée ($error)');
      }
    }

    if (!mounted) return;

    final duration = DateTime.now().difference(_start);
    final xpEarned = _scores.where((score) => score >= 70).length * kXpPerCorrect;
    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Leçon terminée !'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_circle, color: AppColors.success, size: 56),
            const SizedBox(height: 12),
            Text('Score moyen : $avg %'),
            Text('Textes réussis : ${_done.length}/${_texts.length}'),
            Text('Temps passé : ${_formatDuration(duration)}'),
            Text('+$xpEarned XP'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Continuer')),
        ],
      ),
    );
    if (mounted) Navigator.pop(context);
  }

  String _formatDuration(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds.remainder(60);
    return minutes > 0
        ? '$minutes min ${seconds.toString().padLeft(2, '0')} s'
        : '$seconds s';
  }

  // ───────────────────────── Affichage ─────────────────────────

  /// Texte de référence : mots verts (corrects) / rouges (faux ou oubliés) après l'évaluation.
  Widget _coloredText(String text, ShadowingResult? r) {
    final base = AppTextStyles.h2.copyWith(fontSize: 19, height: 1.5);
    if (r == null) return Text(text, style: base);
    final spans = ShadowingEvaluator.spans(text);
    final children = <InlineSpan>[];
    var pos = 0;
    for (var k = 0; k < spans.length; k++) {
      final s = spans[k];
      if (s.start > pos) children.add(TextSpan(text: text.substring(pos, s.start)));
      final ok = k < r.words.length && r.words[k].status == 'correct';
      children.add(TextSpan(
        text: text.substring(s.start, s.end),
        style: TextStyle(
          color: ok ? _green : _red,
          fontWeight: FontWeight.w800,
          decoration: ok ? null : TextDecoration.underline,
          decorationColor: _red,
        ),
      ));
      pos = s.end;
    }
    if (pos < text.length) children.add(TextSpan(text: text.substring(pos)));
    return RichText(text: TextSpan(style: base, children: children));
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingTexts) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_texts.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_loadError ?? 'Aucune phrase disponible pour ce module.',
                    textAlign: TextAlign.center, style: AppTextStyles.body),
                const SizedBox(height: 16),
                if (widget.levelId != null && widget.unitId != null &&
                    widget.moduleId != null && widget.topic != null)
                  ElevatedButton(
                    onPressed: _loadGeneratedTexts,
                    child: const Text('Réessayer'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    final g = genreOf(_t.genre);
    final listening = _phase == _Phase.listening;
    return Scaffold(
      backgroundColor: AppColors.warmBackground,
      appBar: AppBar(
        title: Text('${widget.title}  ${_i + 1}/${_texts.length}'),
        backgroundColor: AppColors.warmBackground,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (_i + 1) / _texts.length,
                minHeight: 8,
                color: AppColors.primary,
                backgroundColor: AppColors.barBg,
              ),
            ),
            if (_lessonExplanation.isNotEmpty) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('1. Explication', style: AppTextStyles.h2.copyWith(fontSize: 17)),
                    const SizedBox(height: 8),
                    Text(_lessonExplanation, style: AppTextStyles.body),
                  ],
                ),
              ),
              if (_lessonExamples.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text('2. Démonstration et exemples',
                    style: AppTextStyles.h2.copyWith(fontSize: 17)),
                const SizedBox(height: 8),
                for (final example in _lessonExamples)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(example['sentence']?.toString() ?? '',
                            style: AppTextStyles.label),
                        const SizedBox(height: 4),
                        if ((example['translation']?.toString() ?? '').trim().isNotEmpty)
                          Text(example['translation'].toString(),
                              style: AppTextStyles.bodySecondary),
                        if ((example['explanation']?.toString() ?? '').isNotEmpty) ...[
                          const SizedBox(height: 5),
                          Text(example['explanation'].toString(),
                              style: AppTextStyles.body),
                        ],
                      ],
                    ),
                  ),
              ],
              const SizedBox(height: 14),
              Text('3. Entraînement oral', style: AppTextStyles.h2.copyWith(fontSize: 17)),
              const SizedBox(height: 8),
            ],

            // ── Carte « série » avec image
            Container(
              padding: const EdgeInsets.fromLTRB(18, 14, 10, 14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                    begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [g.c1, g.c2]),
              ),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22), borderRadius: BorderRadius.circular(20)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(g.icon, color: Colors.white, size: 15),
                        const SizedBox(width: 5),
                        Text(g.label,
                            style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    Text('Épisode ${_i + 1}',
                        style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    Text(_t.title,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, height: 1.15)),
                  ]),
                ),
                KeepColors(child: Image.asset(g.fox, width: 92, height: 92)),
              ]),
            ),
            const SizedBox(height: 14),

            // ── Texte à répéter
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _coloredText(_t.text, _result),
                if (_result != null) ...[
                  const SizedBox(height: 10),
                  const Row(children: [
                    Icon(Icons.circle, size: 10, color: _green),
                    SizedBox(width: 4),
                    Text('correct', style: TextStyle(fontSize: 12)),
                    SizedBox(width: 14),
                    Icon(Icons.circle, size: 10, color: _red),
                    SizedBox(width: 4),
                    Text('à corriger', style: TextStyle(fontSize: 12)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(height: 12),

            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.volume_up),
                  label: const Text('Écouter'),
                  onPressed: listening ? null : () => AudioService.instance.speakCached(_t.text),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.slow_motion_video),
                  label: const Text('Lent'),
                  onPressed: listening ? null : () => AudioService.instance.speakLocal(_t.text, slow: true),
                ),
              ),
            ]),

            if (kApiConfigured) ...[
              const SizedBox(height: 12),
              SegmentedButton<_Engine>(
                segments: const [
                  ButtonSegment(value: _Engine.device, label: Text('Appareil'), icon: Icon(Icons.phone_android)),
                  ButtonSegment(value: _Engine.server, label: Text('Whisper'), icon: Icon(Icons.cloud_outlined)),
                ],
                selected: {_engine},
                onSelectionChanged: (listening || _phase == _Phase.analyzing)
                    ? null
                    : (s) => setState(() => _engine = s.first),
              ),
            ],
            const SizedBox(height: 22),

            // ── Micro
            Center(
              child: _phase == _Phase.analyzing
                  ? const SizedBox(
                  width: 88, height: 88, child: CircularProgressIndicator(color: AppColors.primary))
                  : GestureDetector(
                onTap: _toggleMic,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  padding: EdgeInsets.all(listening ? 10 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: listening ? _red.withValues(alpha: 0.18) : Colors.transparent,
                  ),
                  child: CircleAvatar(
                    radius: 44,
                    backgroundColor: listening ? _red : AppColors.primary,
                    child: Icon(listening ? Icons.stop : Icons.mic, color: Colors.white, size: 40),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                listening
                    ? 'Je t\'écoute… appuie pour terminer'
                    : (_phase == _Phase.analyzing
                    ? 'Analyse en cours…'
                    : (_result == null ? 'Appuie sur le micro et lis le texte' : 'Appuie pour réessayer')),
                style: AppTextStyles.bodySecondary,
              ),
            ),
            if (listening && _live.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: AppColors.primaryLight, borderRadius: BorderRadius.circular(12)),
                child: Text('« $_live »', style: AppTextStyles.body.copyWith(fontStyle: FontStyle.italic)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySecondary.copyWith(color: _red)),
              ),

            if (_result != null) ...[const SizedBox(height: 20), _resultBlock(_result!)],
          ]),
        ),
      ),
    );
  }

  Widget _resultBlock(ShadowingResult r) {
    final color = r.score >= 70 ? _green : (r.score >= 50 ? Colors.orange : _red);
    final label = r.score >= 90
        ? 'Parfait !'
        : (r.score >= 70 ? 'Très bien !' : (r.score >= 50 ? 'Presque, encore un effort' : 'Réessaie, tu peux le faire'));
    final fox = r.score >= 90
        ? 'assets/images/welcome_page_3.webp'
        : (r.score >= 70 ? 'assets/images/welcome_page_2.webp' : 'assets/images/fox_welcome_loop.webp');
    final bad = r.words.where((w) => w.status != 'correct').toList();
    final last = _i >= _texts.length - 1;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        SizedBox(
          width: 84,
          height: 84,
          child: Stack(alignment: Alignment.center, children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: r.score / 100,
                strokeWidth: 9,
                color: color,
                backgroundColor: AppColors.barBg,
              ),
            ),
            Text('${r.score}%', style: AppTextStyles.h2.copyWith(color: color)),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(child: Text(label, style: AppTextStyles.h2.copyWith(fontSize: 19, color: color))),
        KeepColors(child: Image.asset(fox, width: 72, height: 72)),
      ]),
      const SizedBox(height: 16),

      Text('Ce que tu as dit', style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border.withValues(alpha: 0.6)),
        ),
        child: RichText(
          text: TextSpan(
            style: AppTextStyles.body.copyWith(height: 1.5),
            children: [
              for (final h in r.heard)
                TextSpan(
                  text: '${h.word} ',
                  style: TextStyle(color: h.ok ? _green : _red, fontWeight: FontWeight.w700),
                ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),

      if (bad.isEmpty)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: AppColors.successLight, borderRadius: BorderRadius.circular(12)),
          child: const Text('Aucune erreur : tous les mots sont corrects 🎉',
              style: TextStyle(color: _green, fontWeight: FontWeight.w700)),
        )
      else ...[
        Text('À corriger  (touche un mot pour l\'écouter)',
            style: AppTextStyles.label.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final w in bad)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => AudioService.instance.speakLocal(w.word, slow: true),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _red.withValues(alpha: 0.5)),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text.rich(TextSpan(children: [
                    if (w.status == 'missing')
                      const TextSpan(text: 'oublié  ', style: TextStyle(color: _red, fontStyle: FontStyle.italic))
                    else ...[
                      TextSpan(
                          text: w.heard ?? '',
                          style: const TextStyle(color: _red, decoration: TextDecoration.lineThrough)),
                      const TextSpan(text: '  →  '),
                    ],
                    TextSpan(text: w.word, style: const TextStyle(color: _green, fontWeight: FontWeight.w800)),
                  ])),
                  const SizedBox(width: 6),
                  const Icon(Icons.volume_up, size: 16, color: _green),
                ]),
              ),
            ),
        ]),
      ],
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            icon: const Icon(Icons.refresh),
            label: const Text('Réessayer'),
            onPressed: _toggleMic,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            icon: Icon(last ? Icons.flag : Icons.arrow_forward),
            label: Text(last ? 'Terminer' : 'Suivant'),
            onPressed: _next,
          ),
        ),
      ]),
    ]);
  }
}