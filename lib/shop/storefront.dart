import 'package:flutter/widgets.dart';

import '../account/account.dart';
import 'license.dart';

/// Ce que la version des magasins ajoute : l'achat et le compte Trivue.
class Storefront {
  Storefront({License? license, Account? account})
    : license = license ?? License(),
      account = account ?? Account() {
    this.account.onChanged = this.license.identify;
  }

  final License license;
  final Account account;

  /// Efface la copie en ligne de Ma liste. Rend l'erreur.
  Future<String?> Function() eraseOnline = () async => null;

  Future<void> start() async {
    await license.start();
    await account.start();
  }

  /// `null` dans la version personnelle, où tout est ouvert.
  static Storefront? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StorefrontScope>()?.storefront;
}

class StorefrontScope extends InheritedWidget {
  const StorefrontScope({
    super.key,
    required this.storefront,
    required super.child,
  });

  final Storefront? storefront;

  @override
  bool updateShouldNotify(StorefrontScope old) => storefront != old.storefront;
}
