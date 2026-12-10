import 'dart:math';

class WordSpan {
  final int start;
  final int end;
  final String word; // minuscule, apostrophe droite
  const WordSpan(this.start, this.end, this.word);
}

class WordResult {
  final String word;
  final String status; // correct | wrong | missing
  final String? heard; // mot entendu à la place (si wrong)
  const WordResult(this.word, this.status, [this.heard]);
}

class HeardWord {
  final String word;
  final bool ok;
  const HeardWord(this.word, this.ok);
}

class ShadowingResult {
  final String transcript;
  final int score; // 0..100
  final List<WordResult> words; // un par mot du texte de référence (même ordre)
  final List<HeardWord> heard; // mots prononcés, vrais / faux
  const ShadowingResult(this.transcript, this.score, this.words, this.heard);
}

/// Compare la transcription (Whisper ou reconnaissance de l'appareil) au texte de référence,
/// mot par mot (alignement par distance d'édition). Utilisé par TOUS les moteurs : même résultat partout.
class ShadowingEvaluator {
  static final _wordRe = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)*");

  /// Mots d'un texte avec leur position (sert aussi à colorer le texte affiché).
  static List<WordSpan> spans(String text) => [
        for (final m in _wordRe.allMatches(text))
          WordSpan(m.start, m.end, m.group(0)!.toLowerCase().replaceAll('’', "'")),
      ];

  static const _ones = [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', 'nine', 'ten',
    'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', 'sixteen', 'seventeen', 'eighteen', 'nineteen'
  ];
  static const _tens = ['', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', 'eighty', 'ninety'];

  static String _num(int n) {
    if (n < 20) return _ones[n];
    if (n < 100) return n % 10 == 0 ? _tens[n ~/ 10] : '${_tens[n ~/ 10]} ${_ones[n % 10]}';
    return n.toString();
  }

  /// Les moteurs de reconnaissance écrivent souvent « 20 » au lieu de « twenty ».
  static String _digitsToWords(String s) => s.replaceAllMapped(RegExp(r'\d+'), (m) {
        final n = int.tryParse(m.group(0)!);
        return n == null ? m.group(0)! : ' ${_num(n)} ';
      });

  static int _lev(String a, String b) {
    final dp = List.generate(a.length + 1, (i) => List<int>.filled(b.length + 1, 0));
    for (var i = 0; i <= a.length; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= b.length; j++) {
      dp[0][j] = j;
    }
    for (var i = 1; i <= a.length; i++) {
      for (var j = 1; j <= b.length; j++) {
        final c = a[i - 1] == b[j - 1] ? 0 : 1;
        dp[i][j] = min(dp[i - 1][j - 1] + c, min(dp[i - 1][j] + 1, dp[i][j - 1] + 1));
      }
    }
    return dp[a.length][b.length];
  }

  /// Égaux, ou quasi égaux pour les mots longs (tolère une faute de la reconnaissance vocale).
  static bool _similar(String a, String b) =>
      a == b || (a.length >= 5 && b.length >= 5 && _lev(a, b) <= 1);

  static ShadowingResult evaluate(String reference, String transcript) {
    final ref = spans(reference).map((s) => s.word).toList();
    final hyp = spans(_digitsToWords(transcript)).map((s) => s.word).toList();
    final n = ref.length, m = hyp.length;

    final dp = List.generate(n + 1, (_) => List<int>.filled(m + 1, 0));
    for (var i = 0; i <= n; i++) {
      dp[i][0] = i;
    }
    for (var j = 0; j <= m; j++) {
      dp[0][j] = j;
    }
    for (var i = 1; i <= n; i++) {
      for (var j = 1; j <= m; j++) {
        final sub = dp[i - 1][j - 1] + (_similar(ref[i - 1], hyp[j - 1]) ? 0 : 1);
        dp[i][j] = min(sub, min(dp[i - 1][j] + 1, dp[i][j - 1] + 1));
      }
    }

    final words = <WordResult>[];
    final heard = <HeardWord>[];
    var insertions = 0;
    var i = n, j = m;
    while (i > 0 || j > 0) {
      if (i > 0 && j > 0) {
        final sim = _similar(ref[i - 1], hyp[j - 1]);
        if (dp[i][j] == dp[i - 1][j - 1] + (sim ? 0 : 1)) {
          words.add(WordResult(ref[i - 1], sim ? 'correct' : 'wrong', sim ? null : hyp[j - 1]));
          heard.add(HeardWord(hyp[j - 1], sim));
          i--;
          j--;
          continue;
        }
      }
      if (i > 0 && dp[i][j] == dp[i - 1][j] + 1) {
        words.add(WordResult(ref[i - 1], 'missing'));
        i--;
        continue;
      }
      heard.add(HeardWord(hyp[j - 1], false));
      insertions++;
      j--;
    }

    final correct = words.where((w) => w.status == 'correct').length;
    final score = n == 0 ? 0 : (100 * correct / (n + 0.5 * insertions)).round().clamp(0, 100);
    return ShadowingResult(transcript, score, words.reversed.toList(), heard.reversed.toList());
  }
}
