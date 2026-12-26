import '../xtream/models.dart';

/// Un match du Canadien.
class Game {
  const Game({
    required this.start,
    required this.opponent,
    required this.atHome,
    required this.networks,
  });

  static const team = 'MTL';

  /// Prolongation et tirs de barrage compris.
  static const _length = Duration(hours: 4);
  static const _soon = Duration(minutes: 30);
  static const _french = ['RDS', 'RDS2', 'RDSI', 'TVAS', 'TVAS2'];

  final DateTime start;
  final String opponent;
  final bool atHome;

  /// Diffuseurs canadiens, ceux en français d'abord.
  final List<String> networks;

  bool isOver(DateTime now) => !now.isBefore(start.add(_length));
  bool isOn(DateTime now) => !now.isBefore(start) && !isOver(now);

  /// Commencé, ou dans moins de 30 minutes.
  bool isNear(DateTime now) =>
      !now.isBefore(start.subtract(_soon)) && !isOver(now);

  /// Un match de l'horaire de la LNH, ou `null` s'il est illisible, reporté ou
  /// annulé.
  static Game? fromNhl(Map<String, dynamic> json) {
    final start = DateTime.tryParse('${json['startTimeUTC']}');
    final (home, away) = (json['homeTeam'], json['awayTeam']);
    if (start == null ||
        home is! Map<String, dynamic> ||
        away is! Map<String, dynamic> ||
        !const {null, 'OK'}.contains(json['gameScheduleState'])) {
      return null;
    }
    final atHome = home['abbrev'] == team;
    final other = atHome ? away : home;
    final broadcasts = json['tvBroadcasts'];
    final networks = [
      if (broadcasts is List)
        for (final b in broadcasts.whereType<Map<String, dynamic>>())
          if (b['countryCode'] == 'CA') ?asText(b['network']),
    ];
    return Game(
      start: start,
      opponent:
          _name(other['commonName']) ??
          _name(other['placeName']) ??
          asText(other['abbrev']) ??
          '?',
      atHome: atHome,
      networks: [
        ...networks.where(_french.contains),
        ...networks.where((n) => !_french.contains(n)),
      ],
    );
  }

  static String? _name(Object? names) => names is Map<String, dynamic>
      ? asText(names['fr']) ?? asText(names['default'])
      : null;

  static Game fromJson(Map<String, dynamic> json) => Game(
    start: DateTime.fromMillisecondsSinceEpoch(
      json['start'] as int,
      isUtc: true,
    ),
    opponent: json['opponent'] as String,
    atHome: json['atHome'] as bool,
    networks: (json['networks'] as List).cast(),
  );

  Map<String, Object> toJson() => {
    'start': start.millisecondsSinceEpoch,
    'opponent': opponent,
    'atHome': atHome,
    'networks': networks,
  };
}

/// « RDS » plutôt que le code de la LNH, quand il diffère.
String networkName(String code) => switch (code) {
  'RDS2' => 'RDS 2',
  'TVAS' => 'TVA Sports',
  'TVAS2' => 'TVA Sports 2',
  'RDSI' => 'RDS Info',
  'SN' => 'Sportsnet',
  'SN1' => 'Sportsnet One',
  'SNE' => 'Sportsnet East',
  'SNW' => 'Sportsnet West',
  'SN+' => 'Sportsnet+',
  'TSN2' || 'TSN3' || 'TSN4' || 'TSN5' => 'TSN ${code[3]}',
  _ => code,
};
