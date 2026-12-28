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
      title: 'Mon compte',
      error: _error,
      children: widget.storefront.account.id != null
          ? _on()
          : _sent
          ? _waiting()
          : _off(),
    ),
  );

  List<Widget> _off() => [
    const Text(
      'Avec un compte, un seul achat ouvre tous tes appareils, Apple et '
      'Android, et Ma liste te suit. C’est facultatif, et il n’y a pas de mot '
      'de passe : tu reçois un code par courriel.',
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
      decoration: const InputDecoration(
        labelText: 'Ton courriel',
        border: OutlineInputBorder(),
      ),
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: _busy ? null : _send,
      child: Text(_busy ? 'Un instant…' : 'Recevoir un code'),
    ),
    const Text(
      'Ton abonnement IPTV reste sur chaque appareil : Trivue ne l’envoie '
      'jamais.',
    ),
  ];

  List<Widget> _waiting() => [
    Text(
      'Un code est parti à ${_email.text.trim()}. Regarde aussi dans les '
      'indésirables.',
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
      decoration: const InputDecoration(
        labelText: 'Code reçu',
        border: OutlineInputBorder(),
      ),
    ),
    FilledButton(
      onPressed: _busy ? null : _signIn,
      child: Text(_busy ? 'Un instant…' : 'Me connecter'),
    ),
    TextButton(
      onPressed: _busy ? null : () => setState(() => _sent = false),
      child: const Text('Changer de courriel ou renvoyer un code'),
    ),
  ];

  List<Widget> _on() => [
    Text('Connecté : ${widget.storefront.account.email}'),
    Text(
      widget.storefront.license.state == LicenseState.owned
          ? 'Ton achat ouvre chaque appareil où tu te connectes.'
          : 'Aucun achat dans ce compte pour le moment.',
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: _busy ? null : () => Navigator.of(context).pop(),
      child: const Text('Terminé'),
    ),
    TextButton(
      onPressed: _busy
          ? null
          : () => _do(() async {
              await widget.storefront.account.signOut();
              return null;
            }),
      child: const Text('Me déconnecter'),
    ),
    if (_erasing)
      const Text(
        'Le compte et la copie en ligne de Ma liste seront effacés. L’achat '
        'reste valable dans le magasin où tu l’as fait, mais n’ouvrira plus '
        'tes appareils de l’autre magasin.',
      ),
    TextButton(
      onPressed: _busy ? null : _erase,
      child: Text(_erasing ? 'Oui, effacer mon compte' : 'Effacer mon compte'),
    ),
  ];
}
