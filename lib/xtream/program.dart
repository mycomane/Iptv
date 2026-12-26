import 'dart:convert';

import 'models.dart';

/// Une émission du guide.
class Program {
  const Program({required this.title, required this.start, required this.end});

  final String title;
  final DateTime start;
  final DateTime end;

  /// Les titres arrivent en base64. `null` si l'heure ou le titre manque.
  static Program? fromJson(Map<String, dynamic> json) {
    final start = asInt(json['start_timestamp']);
    final end = asInt(json['stop_timestamp']);
    final title = _decode('${json['title'] ?? ''}').trim();
    if (start == null || end == null || title.isEmpty) return null;
    DateTime at(int seconds) =>
        DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    return Program(title: title, start: at(start), end: at(end));
  }

  static String _decode(String text) {
    try {
      return utf8.decode(base64.decode(base64.normalize(text)));
    } on FormatException {
      return text;
    }
  }
}
