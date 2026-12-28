import '../lang.dart';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

/// Ce que le magasin et le compte Trivue savent de cet usager. [trialStart] ne
/// vient que de l'App Store.
typedef Bought = ({bool owned, DateTime? trialStart});

class ShopException implements Exception {
  const ShopException(this.message);

  final String message;
}

/// L'App Store ou Google Play. Les achats rendent `null` si l'usager renonce.
abstract interface class Shop {
  /// Chez Apple, l'essai est un article gratuit; Google n'en permet pas.
  bool get sellsTrial;

  /// Prix affiché par le magasin, dans la monnaie de l'usager.
  Future<String?> price();

  Future<Bought> bought();
  Future<Bought?> buy();
  Future<Bought?> startTrial();
  Future<Bought> restore();

  /// Rattache les achats au compte Trivue. `null` : plus de compte.
  Future<Bought> identify(String? account);
}

/// Les deux magasins, par RevenueCat, qui dit aussi ce que le compte Trivue a
/// acheté ailleurs.
class StoreShop implements Shop {
  StoreShop({String? key}) : _key = key ?? _publicKey;

  /// Clés publiques, faites pour être dans l'appli.
  static const _appleKey = String.fromEnvironment('REVENUECAT_APPLE');
  static const _googleKey = String.fromEnvironment('REVENUECAT_GOOGLE');
  static String get _publicKey =>
      defaultTargetPlatform == TargetPlatform.iOS ? _appleKey : _googleKey;

  static const lifetime = 'trivue_a_vie';
  static const trial = 'trivue_essai_7_jours';
  static const _entitlement = 'trivue';
  static const _device = MethodChannel('trivue/achats');

  final String _key;
  Future<void>? _ready;

  static bool get _onApple => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get sellsTrial => _onApple;

  Future<void> _open() => _ready ??=
      () async {
        if (_key.isEmpty) {
          throw ShopException(
            tr(
              'La boutique n’est pas encore ouverte.',
              'The shop isn’t open yet.',
            ),
          );
        }
        await Purchases.configure(PurchasesConfiguration(_key));
      }().onError<Object>((error, stack) {
        _ready = null;
        Error.throwWithStackTrace(error, stack);
      });

  /// Le magasin de l'appareil répond aussi lui-même : un achat partagé en
  /// famille, un compte Trivue effacé ou une panne de RevenueCat n'y changent
  /// rien.
  static Future<Bought> _with(CustomerInfo? info) async {
    var dates = const <String, int>{};
    try {
      dates = await _device.invokeMapMethod<String, int>('dates') ?? dates;
    } on PlatformException {
      // Pas de Google Play ici : il reste le compte Trivue.
    }
    final trialStart = dates[trial];
    return (
      owned:
          dates.containsKey(lifetime) ||
          (info?.entitlements.active.containsKey(_entitlement) ?? false),
      trialStart: trialStart == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(trialStart),
    );
  }

  Future<T> _guard<T>(Future<T> Function() work) async {
    try {
      await _open();
      return await work();
    } on PlatformException catch (e) {
      throw ShopException(_explain(e));
    }
  }

  static String _explain(PlatformException e) =>
      switch (PurchasesErrorHelper.getErrorCode(e)) {
        PurchasesErrorCode.paymentPendingError => tr(
          'Le paiement attend une approbation. Trivue s’ouvrira dès qu’il sera '
              'accepté.',
          'The payment is waiting for approval. Trivue will unlock as soon as it’s accepted.',
        ),
        PurchasesErrorCode.purchaseNotAllowedError => tr(
          'Les achats sont bloqués sur cet appareil.',
          'Purchases are blocked on this device.',
        ),
        PurchasesErrorCode.receiptAlreadyInUseError ||
        PurchasesErrorCode.receiptInUseByOtherSubscriberError => tr(
          'Cet achat est lié à un compte Trivue. Connecte-toi à ce compte pour '
              'le retrouver ici.',
          'This purchase belongs to a Trivue account. Sign in to that account to use it here.',
        ),
        PurchasesErrorCode.networkError ||
        PurchasesErrorCode.offlineConnectionError => tr(
          'Le magasin est injoignable. Vérifie la connexion.',
          'The store can’t be reached. Check your connection.',
        ),
        _ => tr(
          'Le magasin n’a pas pu répondre. Réessaie dans un instant.',
          'The store couldn’t answer. Try again in a moment.',
        ),
      };

  Future<StoreProduct> _product(String id) async {
    final found = await Purchases.getProducts([
      id,
    ], productCategory: ProductCategory.nonSubscription);
    return found.firstOrNull ??
        (throw ShopException(
          tr(
            'Le magasin n’offre pas cet achat pour le moment.',
            'The store doesn’t offer this purchase right now.',
          ),
        ));
  }

  @override
  Future<String?> price() =>
      _guard(() async => (await _product(lifetime)).priceString);

  @override
  Future<Bought> bought() async {
    try {
      return await _guard(() async => _with(await Purchases.getCustomerInfo()));
    } on ShopException {
      // Sans RevenueCat, on ne sait pas ce que le compte Trivue a acheté.
      final here = await _with(null);
      if (here.owned) return here;
      rethrow;
    }
  }

  Future<Bought?> _buy(String id) => _guard(() async {
    try {
      final result = await Purchases.purchase(
        PurchaseParams.storeProduct(await _product(id)),
      );
      return await _with(result.customerInfo);
    } on PlatformException catch (e) {
      switch (PurchasesErrorHelper.getErrorCode(e)) {
        case PurchasesErrorCode.purchaseCancelledError:
          return null;
        case PurchasesErrorCode.productAlreadyPurchasedError:
          return restore();
        default:
          rethrow;
      }
    }
  });

  @override
  Future<Bought?> buy() => _buy(lifetime);

  @override
  Future<Bought?> startTrial() => _buy(trial);

  @override
  Future<Bought> restore() => _guard(() async {
    await _device.invokeMethod<void>('sync');
    // Si l'appareil retrouve l'achat lui-même, il n'y a rien à déplacer d'un
    // compte Trivue à un autre.
    final here = await _with(null);
    if (here.owned) return here;
    return _with(await Purchases.restorePurchases());
  });

  @override
  Future<Bought> identify(String? account) => _guard(() async {
    if (account == null) {
      return _with(
        await Purchases.isAnonymous
            ? await Purchases.getCustomerInfo()
            : await Purchases.logOut(),
      );
    }
    final before = await _with(await Purchases.getCustomerInfo());
    var info = (await Purchases.logIn(account)).customerInfo;
    // Acheté avant de se connecter : l'achat doit suivre dans le compte.
    if (before.owned && !info.entitlements.active.containsKey(_entitlement)) {
      try {
        info = await Purchases.restorePurchases();
      } on PlatformException {
        // Lié à un autre compte : il reste valable sur cet appareil.
      }
    }
    return _with(info);
  });
}
