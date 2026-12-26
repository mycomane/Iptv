import '../xtream/models.dart';
import 'catalog.dart';
import 'channel_name.dart';

/// Les versions d'une même chaîne, de la meilleure à la plus légère, une seule
/// par qualité. Contient toujours [channel].
Future<List<LiveChannel>> channelVersions(
  Catalog catalog,
  LiveChannel channel,
) async {
  final name = ChannelName.parse(channel.name);
  if (name.base.isEmpty) return [channel];
  final self = await catalog.byStreamId(channel.streamId);
  final place = _words(self.firstOrNull?.category);
  // Deux chaînes de pays différents peuvent porter le même nom, et parfois
  // seule la catégorie les distingue.
  int score(FoundChannel f) {
    final other = ChannelName.parse(f.channel.name);
    return 10 * _words(f.category).intersection(place).length +
        (other.country == name.country ? 5 : 0) +
        // Les flux « RAW » sont plus lourds, sans être mieux classés.
        (other.words.contains('raw') ? 0 : 1);
  }

  final best = <int, FoundChannel>{};
  for (final f in await catalog.byBaseName(name.base)) {
    final other = ChannelName.parse(f.channel.name);
    if (!other.fitsCountry(name) || other.quality == name.quality) continue;
    final known = best[other.quality];
    if (known == null || score(f) > score(known)) best[other.quality] = f;
  }
  final versions = {
    for (final MapEntry(:key, :value) in best.entries) key: value.channel,
    name.quality: channel,
  };
  // « 4K » et « UHD » sont la même définition : passer de l'une à l'autre
  // n'allège rien.
  if (versions.containsKey(4) && name.quality != 3) versions.remove(3);
  return [
    for (final quality in versions.keys.toList()..sort((a, b) => b - a))
      versions[quality]!,
  ];
}

Set<String> _words(String? category) => category == null
    ? const {}
    : ChannelName.parse(category).base.split(' ').toSet();
