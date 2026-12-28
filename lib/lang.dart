import 'package:flutter/foundation.dart';

import 'shop/edition.dart';

/// Pour les essais.
@visibleForTesting
bool? englishForTests;

/// La version des magasins parle anglais, sauf si l'appareil est en français.
bool get english =>
    englishForTests ??
    (shopEdition && PlatformDispatcher.instance.locale.languageCode != 'fr');

/// Les deux textes côte à côte : impossible d'en oublier un.
String tr(String french, String en) => english ? en : french;
