import '../lang.dart';

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../shop/license.dart';
import '../shop/storefront.dart';
import 'form_page.dart';
import 'touch.dart';

/// Le compte Trivue : un courriel, un code, et l'achat suit partout.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.storefront});

  final Storefront storefront;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  bool _sent = false;
  bool _busy = false;

  /// Effacer demande un deuxième appui.
  bool _erasing = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<bool> _do(Future<String?> Function() work) async {
    if (_busy) return false;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await work();
    if (!mounted) return false;
    setState(() {
      _busy = false;
      _error = error;
    });
    return error == null;
  }

  Future<void> _send() async {
    final sent = await _do(
      () => widget.storefront.account.sendCode(_email.text),
    );
    if (sent && mounted) setState(() => _sent = true);
  }

  Future<void> _signIn() async {
    if (!await _do(
      () => widget.storefront.account.signIn(_email.text, _code.text),
    )) {
      return;
    }
    _code.clear();
    if (mounted) setState(() => _sent = false);
  }

  Future<void> _erase() async {
    if (!_erasing) return setState(() => _erasing = true);
    await _do(() async {
      final error = await widget.storefront.eraseOnline();
      return error ?? await widget.storefront.account.erase();
    });
    if (mounted) setState(() => _erasing = false);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.storefront.account,
      widget.storefront.license,
    ]),
    builder: (context, _) => FormPage(
      title: tr('Mon compte', 'My account'),
      error: _error,
      children: widget.storefront.account.id != null
          ? _on()
          : _sent
          ? _waiting()
          : _off(),
    ),
  );

  List<Widget> _off() => [
    Text(
      tr(
        'Avec un compte, un seul achat ouvre tous tes appareils, Apple et '
            'Android, et Ma liste te suit. C’est facultatif, et il n’y a pas de mot '
            'de passe : tu reçois un code par courriel.',
        'With an account, one purchase unlocks all your devices, Apple and Android, and My List follows you. It’s optional, and there’s no password: you get a code by email.',
      ),
    ),
    TextField(
      key: const ValueKey('courriel'),
      controller: _email,
      enabled: !_busy,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.emailAddress,
      autofillHints: const [AutofillHints.email],
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => unawaited(_send()),
      decoration: InputDecoration(
        labelText: tr('Ton courriel', 'Your email'),
        border: OutlineInputBorder(),
      ),
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: _busy ? null : _send,
      child: Text(
        _busy
            ? tr('Un instant…', 'One moment…')
            : tr('Recevoir un code', 'Get a code'),
      ),
    ),
    Text(
      tr(
        'Ton abonnement IPTV reste sur chaque appareil : Trivue ne l’envoie '
            'jamais.',
        'Your IPTV subscription stays on each device: Trivue never sends it.',
      ),
    ),
  ];

  List<Widget> _waiting() => [
    Text(
      tr(
        'Un code est parti à ${_email.text.trim()}. Regarde aussi dans les '
            'indésirables.',
        'A code was sent to ${_email.text.trim()}. Check your spam folder too.',
      ),
    ),
    TextField(
      key: const ValueKey('code'),
      controller: _code,
      enabled: !_busy,
      autofocus: true,
      keyboardType: TextInputType.number,
      autofillHints: const [AutofillHints.oneTimeCode],
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => unawaited(_signIn()),
      decoration: InputDecoration(
        labelText: tr('Code reçu', 'Code received'),
        border: OutlineInputBorder(),
      ),
    ),
    FilledButton(
      onPressed: _busy ? null : _signIn,
      child: Text(
        _busy
            ? tr('Un instant…', 'One moment…')
            : tr('Me connecter', 'Sign in'),
      ),
    ),
    TextButton(
      onPressed: _busy ? null : () => setState(() => _sent = false),
      child: Text(
        tr(
          'Changer de courriel ou renvoyer un code',
          'Change email or resend a code',
        ),
      ),
    ),
  ];

  List<Widget> _on() => [
    Text(
      tr(
        'Connecté : ${widget.storefront.account.email}',
        'Signed in: ${widget.storefront.account.email}',
      ),
    ),
    Text(
      widget.storefront.license.state == LicenseState.owned
          ? tr(
              'Ton achat ouvre chaque appareil où tu te connectes.',
              'Your purchase unlocks every device where you sign in.',
            )
          : tr(
              'Aucun achat dans ce compte pour le moment.',
              'No purchase in this account yet.',
            ),
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: _busy ? null : () => Navigator.of(context).pop(),
      child: Text(tr('Terminé', 'Done')),
    ),
    TextButton(
      onPressed: _busy
          ? null
          : () => _do(() async {
              await widget.storefront.account.signOut();
              return null;
            }),
      child: Text(tr('Me déconnecter', 'Sign out')),
    ),
    if (_erasing)
      Text(
        tr(
          'Le compte et la copie en ligne de Ma liste seront effacés. L’achat '
              'reste valable dans le magasin où tu l’as fait, mais n’ouvrira plus '
              'tes appareils de l’autre magasin.',
          'Your account and the online copy of My List will be erased. Your purchase stays valid in the store where you made it, but will no longer unlock your devices from the other store.',
        ),
      ),
    TextButton(
      onPressed: _busy ? null : _erase,
      child: Text(
        _erasing
            ? tr('Oui, effacer mon compte', 'Yes, delete my account')
            : tr('Effacer mon compte', 'Delete my account'),
      ),
    ),
  ];
}
