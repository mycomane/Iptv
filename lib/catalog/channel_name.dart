/// Ce qu'on tire du nom d'une chaîne, écrit différemment par chaque fournisseur
/// (« FR| TF1 4K », « TF1 ᵁᴴᴰ », « [FR] TF1 FHD »).
class ChannelName {
  const ChannelName._(this.words, this.country, this.base, this.quality);

  factory ChannelName.parse(String name) {
    final text = _plain(name);
    final words = _split(text);
    final prefix = _country.firstMatch(text)?[0];
    final country = prefix == null ? null : _split(prefix).first;
    final kept = _split(text.substring(prefix?.length ?? 0));
    var quality = 0;
    final base = <String>[];
    for (final word in kept) {
      if (_qualities[word] case final value?) {
        if (value > quality) quality = value;
      } else if (!_technical.contains(word)) {
        base.add(word);
      }
    }
    return ChannelName._(
      words,
      country,
      (base.isEmpty ? kept : base).join(' '),
      quality,
    );
  }

  /// Tous les mots du nom, en minuscules et sans accents.
  final List<String> words;

  /// Préfixe de pays (« fr », « ca »), s'il y en a un.
  final String? country;

  /// Nom sans pays ni qualité.
  final String base;

  /// De 0 (inconnue ou SD) à 4 (4K).
  final int quality;

  /// Faux seulement si les deux noms disent des pays différents. « fra » et
  /// « fr » sont le même.
  bool fitsCountry(ChannelName other) {
    final (a, b) = (country, other.country);
    return a == null || b == null || a.startsWith(b) || b.startsWith(a);
  }

  /// « 4K », « UHD »… ou « SD » quand le nom ne dit rien.
  String get qualityLabel => const ['SD', 'HD', 'FHD', 'UHD', '4K'][quality];

  static const _qualities = {
    '8k': 4,
    '4k': 4,
    '2160p': 4,
    'uhd': 3,
    'fhd': 2,
    '1080p': 2,
    'hd': 1,
    '720p': 1,
    'sd': 0,
  };

  static const _technical = {
    'hevc', 'h264', 'h265', 'x265', 'hdr', 'raw', //
    '25fps', '30fps', '50fps', '60fps',
  };

  /// « fr: », « ca| », « |us| », « [fr] », « (uk) » ou « ca - ».
  static final _country = RegExp(
    r'^\s*(?:[|\[(]\s*[a-z]{2,3}\s*[|\])]|[a-z]{2,3}\s*[:|]|[a-z]{2}\s+-\s)',
  );

  static final _separators = RegExp(r'[^\p{L}\p{M}\p{N}+]+', unicode: true);

  /// Les mots d'un texte quelconque, écrits comme [words].
  static List<String> wordsIn(String text) => _split(_plain(text));

  static List<String> _split(String text) =>
      text.split(_separators).where((w) => w.isNotEmpty).toList();

  static const _from =
      'àáâãäåāăąçćčďđèéêëēėęěğìíîïīįıłñńňòóôõöøōőŕřśşšșťţțùúûüūůűųýÿźżž'
      'ᴬᴮᴰᴱᴳᴴᴵᴶᴷᴸᴹᴺᴼᴾᴿᵀᵁⱽᵂ⁰¹²³⁴⁵⁶⁷⁸⁹';
  static const _to =
      'aaaaaaaaacccddeeeeeeeegiiiiiiilnnnoooooooorrsssstttuuuuuuuuyyzzz'
      'abdeghijklmnoprtuvw0123456789';
  static final _letters = {
    for (var i = 0; i < _from.length; i++) _from.codeUnitAt(i): _to[i],
  };

  static String _plain(String text) {
    final out = StringBuffer();
    for (final rune in text.toLowerCase().runes) {
      switch (_letters[rune]) {
        case final letter?:
          out.write(letter);
        case null:
          out.writeCharCode(rune);
      }
    }
    return out.toString().replaceAll('œ', 'oe').replaceAll('æ', 'ae');
  }
}
