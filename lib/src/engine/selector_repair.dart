import 'package:flutter/foundation.dart';

/// A deterministic, non-executing replacement for a missing literal finder.
final class SelectorRepair {
  const SelectorRepair({
    required this.finder,
    required this.previousValue,
    required this.replacement,
    required this.candidateKey,
    required this.score,
    required this.signals,
  });

  final String finder;
  final String previousValue;
  final String replacement;
  final String candidateKey;
  final double score;
  final List<String> signals;

  @override
  bool operator ==(Object other) =>
      other is SelectorRepair &&
      finder == other.finder &&
      previousValue == other.previousValue &&
      replacement == other.replacement &&
      candidateKey == other.candidateKey &&
      score == other.score &&
      listEquals(signals, other.signals);

  @override
  int get hashCode => Object.hash(
    finder,
    previousValue,
    replacement,
    candidateKey,
    score,
    Object.hashAll(signals),
  );

  Map<String, Object?> toJson() => {
    'finder': finder,
    'previousValue': previousValue,
    'replacement': replacement,
    'candidateKey': candidateKey,
    'score': double.parse(score.toStringAsFixed(3)),
    'signals': signals,
  };

  static SelectorRepair? suggest({
    required String finder,
    required String previousValue,
    required List<Map<String, dynamic>> candidates,
  }) {
    final ranked = <({Map<String, dynamic> candidate, double score})>[];
    for (final candidate in candidates) {
      final key = candidate['key'];
      if (key is! String || key.isEmpty) continue;

      final values = switch (finder) {
        'key' => <String>[
          key,
          if (candidate['text'] is String) candidate['text'] as String,
          if (candidate['label'] is String) candidate['label'] as String,
        ],
        'text' => <String>[
          if (candidate['text'] is String) candidate['text'] as String,
        ],
        'label' => <String>[
          if (candidate['label'] is String) candidate['label'] as String,
        ],
        _ => const <String>[],
      };
      if (values.isEmpty) continue;
      final score = values
          .map((value) => _similarity(previousValue, value))
          .fold<double>(0, (best, value) => value > best ? value : best);
      ranked.add((candidate: candidate, score: score));
    }

    ranked.sort((a, b) => b.score.compareTo(a.score));
    if (ranked.isEmpty || ranked.first.score < 0.62) return null;
    if (ranked.length > 1 &&
        ranked.first.score - ranked[1].score < 0.15) {
      return null;
    }

    final winner = ranked.first;
    final candidate = winner.candidate;
    final signals = <String>[];
    if (finder == 'key' &&
        _similarity(previousValue, candidate['key'] as String) ==
        winner.score) {
      signals.add('similar-key');
    }
    if (candidate['text'] is String &&
        _similarity(previousValue, candidate['text'] as String) ==
            winner.score) {
      signals.add('similar-text');
    }
    if (candidate['label'] is String &&
        _similarity(previousValue, candidate['label'] as String) ==
            winner.score) {
      signals.add('similar-label');
    }
    if (candidate['type'] is String) {
      signals.add('type:${candidate['type']}');
    }
    if (candidate['sameType'] == true) signals.add('same-type');
    if (candidate['sameIcon'] == true) signals.add('same-icon');
    final replacement = switch (finder) {
      'text' => candidate['text'],
      'label' => candidate['label'],
      _ => candidate['key'],
    };
    if (replacement is! String || replacement.isEmpty) return null;
    return SelectorRepair(
      finder: finder,
      previousValue: previousValue,
      replacement: replacement,
      candidateKey: candidate['key'] as String,
      score: winner.score,
      signals: List.unmodifiable(signals),
    );
  }

  static double _similarity(String left, String right) {
    final a = _normalize(left);
    final b = _normalize(right);
    if (a.isEmpty || b.isEmpty || a.length > 128 || b.length > 128) return 0;
    if (a == b) return 1;
    final distance = _levenshtein(a, b);
    return 1 - distance / (a.length > b.length ? a.length : b.length);
  }

  static String _normalize(String value) => value
      .toLowerCase()
      .replaceAll(RegExp(r'[\s\-_.,:;!?()\[\]{}<>/\\]+'), '');

  static int _levenshtein(String a, String b) {
    var previous = List<int>.generate(b.length + 1, (i) => i);
    for (var i = 0; i < a.length; i++) {
      final current = List<int>.filled(b.length + 1, 0)..[0] = i + 1;
      for (var j = 0; j < b.length; j++) {
        final substitution = previous[j] + (a[i] == b[j] ? 0 : 1);
        current[j + 1] = [
          current[j] + 1,
          previous[j + 1] + 1,
          substitution,
        ].reduce((x, y) => x < y ? x : y);
      }
      previous = current;
    }
    return previous.last;
  }
}
