import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../trends/trends.dart';
import 'touch.dart';

/// La clé qui donne accès au classement de TMDB.
class TrendsScreen extends StatefulWidget {
  const TrendsScreen({super.key, required this.trends});

  final Trends trends;

  @override
  State<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends State<TrendsScreen> {
  final _key = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.trends.use(_key.text.trim());
    if (!mounted) return;
    if (error == null) return Navigator.of(context).pop();
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _forget() async {
    await widget.trends.forget();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final enabled = widget.trends.enabled;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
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
                        const ScreenBack(),
                        Expanded(
                          child: Text(
                            'Tendances',
                            style: theme.textTheme.headlineMedium,
                          ),
                        ),
                      ],
                    ),
                    Text(
                      enabled
                          ? 'Les tendances sont actives. Tu peux changer la '
                                'clé ici.'
                          : 'L’accueil montrera les films et les séries '
                                'populaires cette semaine, seulement ceux de '
                                'ta liste. Il faut une clé gratuite de '
                                'themoviedb.org (réglages du compte, API).',
                    ),
                    TextField(
                      controller: _key,
                      enabled: !_busy,
                      autofocus: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => unawaited(_submit()),
                      decoration: const InputDecoration(
                        labelText: 'Clé d’API TMDB (32 caractères)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (_error case final error?)
                      Text(
                        error,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
                      ),
                    FilledButton(
                      onPressed: _busy ? null : _submit,
                      child: Text(_busy ? 'Vérification…' : 'Enregistrer'),
                    ),
                    if (enabled)
                      TextButton(
                        onPressed: _busy ? null : _forget,
                        child: const Text('Retirer les tendances'),
                      ),
                    Text(
                      'This product uses the TMDB API but is not endorsed or '
                      'certified by TMDB.',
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
    );
  }
}
