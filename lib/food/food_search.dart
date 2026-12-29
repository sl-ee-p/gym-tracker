/// Finds foods by name: whole words or their beginnings, in any order,
/// accents and capitals aside, and a plural for its singular: "uova" finds
/// "Uovo". Those that start with what was asked come first, then the
/// shortest names.
List<T> searchFoods<T>(
  String query,
  Iterable<T> foods,
  String Function(T) nameOf,
) {
  final asked = [for (final word in _words(query)) (word, _stem(word))];
  if (asked.isEmpty) return foods.toList();
  bool fits(String word, (String, String) ask) =>
      word.startsWith(ask.$1) || _stem(word) == ask.$2;

  final hits = <({T food, int later, int words, int at})>[];
  for (final (at, food) in foods.indexed) {
    final words = _words(nameOf(food));
    if (!asked.every((ask) => words.any((word) => fits(word, ask)))) continue;
    hits.add((
      food: food,
      later: fits(words.first, asked.first) ? 0 : 1,
      words: words.length,
      at: at,
    ));
  }
  hits.sort((a, b) {
    if (a.later != b.later) return a.later - b.later;
    return a.words != b.words ? a.words - b.words : a.at - b.at;
  });
  return [for (final hit in hits) hit.food];
}

const _plain = {
  'à': 'a', 'á': 'a', 'â': 'a', 'ä': 'a', 'è': 'e', 'é': 'e', 'ê': 'e', //
  'ë': 'e', 'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ò': 'o', 'ó': 'o', //
  'ô': 'o', 'ö': 'o', 'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', //
  'ñ': 'n',
};

List<String> _words(String text) => [
  for (final word
      in text
          .toLowerCase()
          .split('')
          .map((c) => _plain[c] ?? c)
          .join()
          .split(RegExp(r'[^\p{L}\p{N}]+', unicode: true)))
    if (word.isNotEmpty) word,
];

String _stem(String word) => word.length < 4
    ? word
    : word.replaceFirst(RegExp(r'(ies|es|[aeiosy])$'), '');
