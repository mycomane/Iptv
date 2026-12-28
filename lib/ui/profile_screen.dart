import '../lang.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../profile/profile_store.dart';
import '../xtream/client.dart';
import '../xtream/models.dart';
import '../version.dart';
import 'touch.dart';

/// Saisie des accès Xtream. Vérifie la connexion avant d'enregistrer.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({
    super.key,
    required this.store,
    required this.createClient,
    required this.onSaved,
    this.initial,
    this.onCancel,
  });

  final ProfileStore store;
  final XtreamClient Function(XtreamProfile) createClient;
  final ValueChanged<XtreamProfile> onSaved;
  final XtreamProfile? initial;
  final VoidCallback? onCancel;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _name = TextEditingController(text: widget.initial?.name);
  late final _server = TextEditingController(
    text: widget.initial?.server.toString(),
  );
  late final _username = TextEditingController(text: widget.initial?.username);
  late final _password = TextEditingController(text: widget.initial?.password);

  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final field in [_name, _server, _username, _password]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final server = XtreamProfile.parseServer(_server.text);
    if (server == null) {
      setState(
        () => _error = tr(
          'Adresse du serveur invalide.',
          'Invalid server address.',
        ),
      );
      return;
    }
    if (_username.text.trim().isEmpty || _password.text.trim().isEmpty) {
      setState(
        () => _error = tr(
          'Entre l’utilisateur et le mot de passe.',
          'Enter the username and password.',
        ),
      );
      return;
    }
    final name = _name.text.trim();
    final profile = XtreamProfile(
      name: name.isEmpty ? tr('Mon abonnement', 'My subscription') : name,
      server: server,
      username: _username.text.trim(),
      password: _password.text.trim(),
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    final client = widget.createClient(profile);
    String? error;
    try {
      await client.account();
      await widget.store.save(profile);
    } on XtreamException catch (e) {
      error = e.message;
    } on PlatformException {
      error = tr(
        'Impossible d’enregistrer le profil sur cet appareil.',
        'The profile couldn’t be saved on this device.',
      );
    } finally {
      client.close();
    }
    if (!mounted) return;
    if (error == null) return widget.onSaved(profile);
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return PopScope(
      canPop: widget.onCancel == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onCancel?.call();
      },
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                // Un champ de texte garde les flèches pour lui; à la manette,
                // haut et bas doivent changer de champ.
                child: CallbackShortcuts(
                  bindings: {
                    const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                        FocusManager.instance.primaryFocus?.nextFocus(),
                    const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                        FocusManager.instance.primaryFocus?.previousFocus(),
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [
                      Row(
                        children: [
                          if (touchOnly && widget.onCancel != null)
                            BackButton(onPressed: widget.onCancel),
                          Expanded(
                            child: Text(
                              tr('Ton abonnement', 'Your subscription'),
                              style: theme.textTheme.headlineMedium,
                            ),
                          ),
                        ],
                      ),
                      _field(
                        _name,
                        tr(
                          'Nom du profil (facultatif)',
                          'Profile name (optional)',
                        ),
                      ),
                      _field(
                        _server,
                        tr(
                          'Serveur (http://adresse:port)',
                          'Server (http://address:port)',
                        ),
                        keyboard: TextInputType.url,
                      ),
                      _field(_username, tr('Utilisateur', 'Username')),
                      _field(
                        _password,
                        tr('Mot de passe', 'Password'),
                        obscure: !_showPassword,
                        last: true,
                      ),
                      SwitchListTile(
                        title: Text(
                          tr('Afficher le mot de passe', 'Show password'),
                        ),
                        value: _showPassword,
                        onChanged: (v) => setState(() => _showPassword = v),
                      ),
                      if (_error case final error?)
                        Text(
                          error,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: theme.colorScheme.error,
                          ),
                        ),
                      FilledButton(
                        style: _buttonStyle(theme.colorScheme),
                        onPressed: _busy ? null : _submit,
                        child: Text(
                          _busy
                              ? tr('Connexion…', 'Connecting…')
                              : tr('Se connecter', 'Connect'),
                        ),
                      ),
                      if (widget.onCancel case final cancel?)
                        TextButton(
                          onPressed: cancel,
                          child: Text(tr('Annuler', 'Cancel')),
                        ),
                      Text(
                        'Version $appVersion',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyle _buttonStyle(ColorScheme colors) => ButtonStyle(
    padding: const WidgetStatePropertyAll(EdgeInsets.all(18)),
    side: WidgetStateProperty.resolveWith(
      (states) => states.highlighted
          ? BorderSide(color: colors.onSurface, width: 3)
          : null,
    ),
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    TextInputType? keyboard,
    bool obscure = false,
    bool last = false,
  }) => TextField(
    controller: controller,
    enabled: !_busy,
    obscureText: obscure,
    keyboardType: keyboard,
    autocorrect: false,
    enableSuggestions: false,
    textInputAction: last ? TextInputAction.done : TextInputAction.next,
    onSubmitted: last ? (_) => _submit() : null,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );
}
