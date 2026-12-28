import '../lang.dart';

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../sync/sync_server.dart';
import 'shop.dart';
import 'trial_server.dart';

enum LicenseState {
  /// On ne sait pas encore, ou le magasin est injoignable.
  unknown,

  /// Ni essai, ni achat.
  fresh,
  trial,
  expired,
  owned,
}

/// Retient la dernière réponse, pour regarder sans réseau.
class LicenseMemory {
  const LicenseMemory([this._storage = const FlutterSecureStorage()]);

  static const _name = 'licence';

  final FlutterSecureStorage _storage;

  Future<String?> load() => _storage.read(key: _name);
  Future<void> save(String text) => _storage.write(key: _name, value: text);
}

/// Le droit de regarder : 7 jours d'essai complet, puis un seul achat.
class License extends ChangeNotifier {
  License({
    Shop? shop,
    TrialServer? trials,
    this._memory = const LicenseMemory(),
    this._clock = DateTime.now,
  }) : _shop = shop ?? StoreShop(),
       _trials = trials ?? TrialServer();

  static const trialLength = Duration(days: 7);

  final Shop _shop;
  final TrialServer _trials;
  final LicenseMemory _memory;
  final DateTime Function() _clock;

  bool _known = false;
  bool _owned = false;
  DateTime? _trialStart;

  /// L'heure la plus tardive déjà vue : reculer l'horloge ne rallonge rien.
  DateTime? _seen;
  Future<void> _turn = Future.value();
  bool _disposed = false;

  /// Prix du magasin, quand il a répondu.
  String? price;

  DateTime get _now {
    final (now, seen) = (_clock(), _seen);
    return seen != null && seen.isAfter(now) ? seen : now;
  }

  LicenseState get state {
    if (_owned) return LicenseState.owned;
    if (_trialStart case final start?) {
      return _now.isBefore(start.add(trialLength))
          ? LicenseState.trial
          : LicenseState.expired;
    }
    return _known ? LicenseState.fresh : LicenseState.unknown;
  }

  bool get canWatch =>
      state == LicenseState.owned || state == LicenseState.trial;

  /// Jours qui restent, celui-ci compris.
  int get daysLeft => switch (_trialStart) {
    final start? =>
      (start.add(trialLength).difference(_now).inMinutes / (24 * 60))
          .ceil()
          .clamp(0, trialLength.inDays),
    null => trialLength.inDays,
  };

  Future<void> start() => _alone(() async {
    try {
      if (jsonDecode(await _memory.load() ?? 'null') case {
        'achat': final bool owned,
        'essai': final int? trial,
        'vu': final int seen,
      }) {
        _owned = owned;
        _trialStart = trial == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(trial);
        _seen = DateTime.fromMillisecondsSinceEpoch(seen);
      }
    } on Exception {
      // Illisible : le magasin redira ce qui est acheté.
    }
    _notify();
  }).then((_) => refresh());

  /// Redemande au magasin. Rend l'erreur; en attendant, on garde ce qu'on sait.
  Future<String?> refresh() => _ask(_shop.bought);

  Future<String?> buy() => _ask(_shop.buy);
  Future<String?> restore() => _ask(_shop.restore);
  Future<String?> identify(String? account) =>
      _ask(() => _shop.identify(account));

  Future<String?> startTrial() => _ask(() async {
    if (_shop.sellsTrial) return _shop.startTrial();
    _trialStart = await _trials.started(begin: true) ?? _now;
    return _shop.bought();
  });

  Future<void> loadPrice() async {
    try {
      price = await _shop.price();
      _notify();
    } on Exception {
      // L'écran montre le prix prévu en attendant.
    }
  }

  Future<String?> _ask(Future<Bought?> Function() ask) => _alone(() async {
    String? error;
    try {
      if (await ask() case final bought?) {
        _owned = bought.owned;
        _trialStart = bought.trialStart ?? _trialStart;
        if (!_owned && _trialStart == null && !_shop.sellsTrial) {
          _trialStart = await _trials.started();
        }
        _known = true;
      }
    } on ShopException catch (e) {
      error = e.message;
    } on SyncException {
      error = tr(
        'Impossible de vérifier l’essai. Vérifie la connexion.',
        'The trial couldn’t be checked. Check your connection.',
      );
    } on Exception {
      error = tr(
        'Le magasin n’a pas pu répondre. Réessaie dans un instant.',
        'The store couldn’t answer. Try again in a moment.',
      );
    }
    await _save();
    _notify();
    return error;
  });

  Future<void> _save() async {
    _seen = _now;
    try {
      await _memory.save(
        jsonEncode({
          'achat': _owned,
          'essai': _trialStart?.millisecondsSinceEpoch,
          'vu': _seen!.millisecondsSinceEpoch,
        }),
      );
    } on Exception {
      // Le magasin sera redemandé au prochain départ.
    }
  }

  Future<T> _alone<T>(Future<T> Function() work) {
    final done = _turn.then((_) => work());
    _turn = done.then((_) {}, onError: (_) {});
    return done;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
