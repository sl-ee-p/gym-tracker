/// Foods with their names taken apart, ready to be searched on every letter
/// typed.
class FoodIndex<T> {
  FoodIndex(Iterable<T> foods, String Function(T) nameOf)
    : _foods = [
        for (final food in foods)
          (
            food,
            [for (final word in _words(nameOf(food))) (word, _stem(word))],
          ),
      ];

  final List<(T, List<_Word>)> _foods;

  /// Whole words or their beginnings, in any order, accents and capitals
  /// aside, and a plural for its singular: "uova" finds "Uovo". Those that
  /// start with what was asked come first, as typed before by their stem
  /// ("pesce" has the one of "Pesca"), then the shortest names.
  List<T> search(String query) {
    final asked = [for (final word in _words(query)) (word, _stem(word))];
    if (asked.isEmpty) return [for (final (food, _) in _foods) food];
    bool fits(_Word word, _Word ask) =>
        word.$1.startsWith(ask.$1) || word.$2 == ask.$2;

    final hits = <({T food, int later, int words, int at})>[];
    for (final (at, (food, words)) in _foods.indexed) {
      if (!asked.every((ask) => words.any((word) => fits(word, ask)))) continue;
      hits.add((
        food: food,
        later: words.first.$1.startsWith(asked.first.$1)
            ? 0
            : fits(words.first, asked.first)
            ? 1
            : 2,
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
}

/// A word and its stem.
typedef _Word = (String, String);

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
          .split(_gaps))
    if (word.isNotEmpty) word,
];

String _stem(String word) =>
    word.length < 4 ? word : word.replaceFirst(_ending, '');

final _gaps = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _ending = RegExp(r'(ies|es|[aeiosy])$');
