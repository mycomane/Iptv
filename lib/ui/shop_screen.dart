import '../lang.dart';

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
  return days <= 1
      ? tr('Essai : dernier jour', 'Trial: last day')
      : tr('Essai : $days jours restants', 'Trial: $days days left');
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
          LicenseState.fresh => tr(
            'Essaie Trivue pendant 7 jours',
            'Try Trivue for 7 days',
          ),
          LicenseState.expired => tr(
            'Ton essai est terminé',
            'Your trial is over',
          ),
          LicenseState.owned => tr('Merci!', 'Thank you!'),
          _ => tr('Trivue à vie', 'Trivue for life'),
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
    Text(tr('Je demande au magasin où tu en es.', 'Checking with the store.')),
    if (_busy)
      const Center(child: CircularProgressIndicator())
    else
      FilledButton(
        autofocus: !touchOnly,
        onPressed: () => _do(_license.refresh, leave: false),
        child: Text(tr('Réessayer', 'Try again')),
      ),
    ..._already(),
  ];

  List<Widget> _thanks() => [
    Text(
      tr(
        'Trivue est à toi, à vie. Avec un compte Trivue, le même achat ouvre '
            'aussi tes autres appareils, Apple et Android.',
        'Trivue is yours, for life. With a Trivue account, the same purchase also unlocks your other devices, Apple and Android.',
      ),
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: () => Navigator.of(context).pop(),
      child: Text(tr('Terminé', 'Done')),
    ),
    _accountButton(),
  ];

  List<Widget> _offer(LicenseState state) {
    final price =
        _license.price ??
        tr('19,99 \$ CA (14,99 \$ US)', '\$14.99 US (\$19.99 CA)');
    return [
      Text(switch (state) {
        LicenseState.fresh => tr(
          'Tout est ouvert pendant 7 jours, gratuitement et sans carte de '
              'crédit. Après, tu peux encore ouvrir Trivue et voir tes listes, '
              'mais plus rien ne joue avant l’achat.',
          'Everything is unlocked for 7 days, free and without a credit card. After that, you can still open Trivue and see your lists, but nothing plays until you buy it.',
        ),
        LicenseState.expired => tr(
          'Tes listes et tes profils sont encore là. Pour regarder de nouveau, '
              'il reste un seul achat à faire.',
          'Your lists and profiles are still here. To watch again, there’s just one purchase to make.',
        ),
        _ => tr(
          '${trialLeft(_license)}. Tout est ouvert d’ici là; ensuite, plus rien '
              'ne joue avant l’achat.',
          '${trialLeft(_license)}. Everything is unlocked until then; after that, nothing plays until you buy it.',
        ),
      }),
      Text(
        tr(
          '$price, une seule fois. Pas d’abonnement, pas de pub. Les taxes '
              's’ajoutent selon l’endroit.',
          '$price, one time. No subscription, no ads. Taxes are added depending on where you live.',
        ),
      ),
      if (state == LicenseState.fresh)
        FilledButton(
          autofocus: !touchOnly,
          onPressed: _busy ? null : () => _do(_license.startTrial),
          child: Text(
            _busy
                ? tr('Un instant…', 'One moment…')
                : tr('Commencer mes 7 jours', 'Start my 7 days'),
          ),
        ),
      if (state == LicenseState.fresh)
        FilledButton.tonal(
          onPressed: _busy ? null : () => _do(_license.buy),
          child: Text(tr('Acheter tout de suite', 'Buy now')),
        )
      else
        FilledButton(
          autofocus: !touchOnly,
          onPressed: _busy ? null : () => _do(_license.buy),
          child: Text(
            _busy
                ? tr('Un instant…', 'One moment…')
                : tr('Acheter Trivue à vie', 'Buy Trivue for life'),
          ),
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
              nothing: tr(
                'Aucun achat de Trivue trouvé ici.',
                'No Trivue purchase found here.',
              ),
            ),
      child: Text(tr('Restaurer mes achats', 'Restore my purchases')),
    ),
    _accountButton(),
    Text(
      tr(
        'Trivue est un lecteur : il ne fournit aucune chaîne ni aucun film.',
        'Trivue is a player: it doesn’t provide any channels or movies.',
      ),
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
          ? tr('J’ai un compte Trivue', 'I have a Trivue account')
          : tr('Mon compte Trivue', 'My Trivue account'),
    ),
  );
}
