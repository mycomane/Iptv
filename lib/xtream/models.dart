import '../lang.dart';

/// Les serveurs Xtream mélangent les types : un même champ arrive en nombre
/// chez l'un et en texte chez l'autre. Toute lecture passe donc par ces deux
/// fonctions.
int? asInt(Object? value) => switch (value) {
  int v => v,
  num v => v.toInt(),
  String v => int.tryParse(v.trim()),
  _ => null,
};

String? asText(Object? value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

/// Accès à un serveur Xtream.
class XtreamProfile {
  const XtreamProfile({
    required this.name,
    required this.server,
    required this.username,
    required this.password,
  });

  final String name;

  /// Adresse du serveur, sans barre oblique finale (`http://hote:8080`).
  final Uri server;
  final String username;
  final String password;

  /// Accepte `hote`, `hote:8080` ou une adresse complète. Rend `null` si le
  /// texte n'est pas une adresse web.
  static Uri? parseServer(String input) {
    var text = input.trim();
    if (text.isEmpty) return null;
    if (!text.contains('://')) text = 'http://$text';
    final uri = Uri.tryParse(text);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return Uri(
      scheme: uri.scheme,
      host: uri.host,
      port: uri.hasPort ? uri.port : null,
      path: uri.path.replaceFirst(
        RegExp(r'(/(player_api|get|xmltv|panel_api)\.php)?/*$'),
        '',
      ),
    );
  }
}

class XtreamAccount {
  const XtreamAccount({
    required this.status,
    required this.maxConnections,
    required this.activeConnections,
    required this.expiresAt,
  });

  factory XtreamAccount.fromJson(Map<String, dynamic> json) {
    final expiry = asInt(json['exp_date']);
    return XtreamAccount(
      status: asText(json['status']) ?? 'inconnu',
      maxConnections: asInt(json['max_connections']),
      activeConnections: asInt(json['active_cons']),
      expiresAt: expiry == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(expiry * 1000),
    );
  }

  final String status;
  final int? maxConnections;
  final int? activeConnections;
  final DateTime? expiresAt;
}

class LiveCategory {
  const LiveCategory({required this.id, required this.name});

  static LiveCategory? fromJson(Map<String, dynamic> json) {
    final id = asText(json['category_id']);
    if (id == null) return null;
    return LiveCategory(id: id, name: asText(json['category_name']) ?? id);
  }

  final String id;
  final String name;
}

class LiveChannel {
  const LiveChannel({
    required this.streamId,
    required this.name,
    this.categoryId,
    this.logo,
    this.epgChannelId,
  });

  static LiveChannel? fromJson(Map<String, dynamic> json) {
    final id = asInt(json['stream_id']);
    if (id == null) return null;
    return LiveChannel(
      streamId: id,
      name: asText(json['name']) ?? tr('Chaîne $id', 'Channel $id'),
      categoryId: asText(json['category_id']),
      logo: asText(json['stream_icon']),
      epgChannelId: asText(json['epg_channel_id']),
    );
  }

  final int streamId;
  final String name;
  final String? categoryId;
  final String? logo;
  final String? epgChannelId;
}

// PHP envoie une liste vide à la place d'une carte vide.
Map<String, dynamic> asMap(Object? value) =>
    value is Map<String, dynamic> ? value : const {};
