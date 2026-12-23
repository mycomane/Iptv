import 'package:flutter/services.dart';

const _channel = MethodChannel('iptv/device');

/// Mémoire libre en octets, selon `ActivityManager.getMemoryInfo`.
/// `null` sur iPhone, où l'appli ne la mesure pas encore.
Future<int?> availableMemory() async {
  try {
    return await _channel.invokeMethod<int>('availableMemory');
  } on MissingPluginException {
    return null;
  }
}
