// Author: SatnamSinghToor (ਲਲੋਦਾ) | Created UTC: 2026-12-19T11:20:09Z | Description: Application source for search match.

library;

int levenshtein(String a, String b) {
  if (a == b) return 0;
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;
  var previous = List<int>.generate(b.length + 1, (i) => i);
  var current = List<int>.filled(b.length + 1, 0);
  for (var i = 0; i < a.length; i++) {
    current[0] = i + 1;
    for (var j = 0; j < b.length; j++) {
      final cost = a[i] == b[j] ? 0 : 1;
      current[j + 1] = [
        current[j] + 1,
        previous[j + 1] + 1,
        previous[j] + cost,
      ].reduce((x, y) => x < y ? x : y);
    }
    final swap = previous;
    previous = current;
    current = swap;
  }
  return previous[b.length];
}

int _typoBudget(int length) {
  if (length <= 3) return 0;
  if (length <= 6) return 1;
  return 2;
}

bool wordMatches(String word, String target) {
  if (word.isEmpty || target.isEmpty) return false;
  if (target.contains(word)) return true;
  if (word.length < 4) return false;
  final budget = _typoBudget(word.length);
  if (budget == 0) return false;

  for (final piece in [target, ...target.split(RegExp(r'\s+'))]) {
    if (piece.length < word.length - budget) continue;
    if (levenshtein(word, piece) <= budget) return true;
  }
  return false;
}

int fieldScore(String word, String? field) {
  if (field == null || field.isEmpty) return 0;
  final f = field.toLowerCase();
  final w = word.toLowerCase();
  if (f == w) return 4;
  if (f.startsWith(w)) return 3;
  if (wordMatches(w, f)) return 2;
  return 0;
}

List<String> nearestTerms(
  String query,
  Iterable<String> vocabulary, {
  int take = 3,
}) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return const [];
  final budget = _typoBudget(q.length) + 1;
  final scored = <MapEntry<String, int>>[];
  final seen = <String>{};
  for (final term in vocabulary) {
    final t = term.trim();
    if (t.isEmpty || !seen.add(t.toLowerCase())) continue;
    final dist = levenshtein(q, t.toLowerCase());
    if (dist <= budget) scored.add(MapEntry(t, dist));
  }
  scored.sort((a, b) => a.value.compareTo(b.value));
  return scored.take(take).map((e) => e.key).toList();
}
