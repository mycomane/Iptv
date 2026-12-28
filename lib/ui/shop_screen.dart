import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../shop/license.dart';
import '../shop/storefront.dart';
import 'account_screen.dart';
import 'form_page.dart';
import 'touch.dart';

/// Vrai si la lecture peut commencer. Sinon, ouvre l'écran d'achat et attend la
/// réponse.
Future<bool> mayWatch(BuildContext context) async {
  final storefront = Storefront.of(context);
  if (storefront == null || storefront.license.canWatch) return true;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => ShopScreen(storefront: storefront)),
  );
  return storefront.license.canWatch;
}

/// « Essai : 5 jours restants », ou rien.
String? trialLeft(License license) {
  if (license.state != LicenseState.trial) return null;
  final days = license.daysLeft;
  return days <= 1 ? 'Essai : dernier jour' : 'Essai : $days jours restants';
}

/// L'essai, l'achat unique et la restauration.
class ShopScreen extends StatefulWidget {
  const ShopScreen({super.key, required this.storefront});

  final Storefront storefront;

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  bool _busy = false;
  String? _message;

  License get _license => widget.storefront.license;

  @override
  void initState() {
    super.initState();
    unawaited(_license.loadPrice());
    if (_license.state == LicenseState.unknown) {
      unawaited(_do(_license.refresh, leave: false));
    }
  }

  /// [nothing] : quoi dire quand le magasin répond, sans rien débloquer.
  Future<void> _do(
    Future<String?> Function() work, {
    String? nothing,
    bool leave = true,
  }) async {
    if (_busy) return;
    _busy = true;
    // Appelé aussi pendant l'ouverture de l'écran.
    await Future<void>.value();
    if (!mounted) return;
    setState(() => _message = null);
    final before = _license.state;
    final error = await work();
    if (!mounted) return;
    if (leave && _license.canWatch && _license.state != before) {
      return Navigator.of(context).pop();
    }
    setState(() {
      _busy = false;
      _message = error ?? (_license.canWatch ? null : nothing);
    });
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_license, widget.storefront.account]),
    builder: (context, _) {
      final state = _license.state;
      return FormPage(
        title: switch (state) {
          LicenseState.fresh => 'Essaie Trivue pendant 7 jours',
          LicenseState.expired => 'Ton essai est terminé',
          LicenseState.owned => 'Merci!',
          _ => 'Trivue à vie',
        },
        error: _message,
        children: state == LicenseState.owned
            ? _thanks()
            : state == LicenseState.unknown
            ? _waiting()
            : _offer(state),
      );
    },
  );

  List<Widget> _waiting() => [
    const Text('Je demande au magasin où tu en es.'),
    if (_busy)
      const Center(child: CircularProgressIndicator())
    else
      FilledButton(
        autofocus: !touchOnly,
        onPressed: () => _do(_license.refresh, leave: false),
        child: const Text('Réessayer'),
      ),
    ..._already(),
  ];

  List<Widget> _thanks() => [
    const Text(
      'Trivue est à toi, à vie. Avec un compte Trivue, le même achat ouvre '
      'aussi tes autres appareils, Apple et Android.',
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: () => Navigator.of(context).pop(),
      child: const Text('Terminé'),
    ),
    _accountButton(),
  ];

  List<Widget> _offer(LicenseState state) {
    final price = _license.price ?? '19,99 \$ CA (14,99 \$ US)';
    return [
      Text(switch (state) {
        LicenseState.fresh =>
          'Tout est ouvert pendant 7 jours, gratuitement et sans carte de '
              'crédit. Après, tu peux encore ouvrir Trivue et voir tes listes, '
              'mais plus rien ne joue avant l’achat.',
        LicenseState.expired =>
          'Tes listes et tes profils sont encore là. Pour regarder de nouveau, '
              'il reste un seul achat à faire.',
        _ =>
          '${trialLeft(_license)}. Tout est ouvert d’ici là; ensuite, plus rien '
              'ne joue avant l’achat.',
      }),
      Text(
        '$price, une seule fois. Pas d’abonnement, pas de pub. Les taxes '
        's’ajoutent selon l’endroit.',
      ),
      if (state == LicenseState.fresh)
        FilledButton(
          autofocus: !touchOnly,
          onPressed: _busy ? null : () => _do(_license.startTrial),
          child: Text(_busy ? 'Un instant…' : 'Commencer mes 7 jours'),
        ),
      if (state == LicenseState.fresh)
        FilledButton.tonal(
          onPressed: _busy ? null : () => _do(_license.buy),
          child: const Text('Acheter tout de suite'),
        )
      else
        FilledButton(
          autofocus: !touchOnly,
          onPressed: _busy ? null : () => _do(_license.buy),
          child: Text(_busy ? 'Un instant…' : 'Acheter Trivue à vie'),
        ),
      ..._already(),
    ];
  }

  List<Widget> _already() => [
    TextButton(
      onPressed: _busy
          ? null
          : () => _do(
              _license.restore,
              nothing: 'Aucun achat de Trivue trouvé ici.',
            ),
      child: const Text('Restaurer mes achats'),
    ),
    _accountButton(),
    const Text(
      'Trivue est un lecteur : il ne fournit aucune chaîne ni aucun film.',
      textAlign: TextAlign.center,
    ),
  ];

  Widget _accountButton() => TextButton(
    onPressed: _busy
        ? null
        : () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AccountScreen(storefront: widget.storefront),
            ),
          ),
    child: Text(
      widget.storefront.account.id == null
          ? 'J’ai un compte Trivue'
          : 'Mon compte Trivue',
    ),
  );
}
