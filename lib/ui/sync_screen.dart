import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../sync/sync.dart';
import 'panes.dart';
import 'touch.dart';

/// Relie deux appareils avec un code, pour partager « Ma liste » et les
/// reprises.
class SyncScreen extends StatefulWidget {
  const SyncScreen({super.key, required this.sync});

  final Sync sync;

  @override
  State<SyncScreen> createState() => _SyncScreenState();
}

class _SyncScreenState extends State<SyncScreen> {
  final _code = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _do(Future<String?> Function() work) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await work();
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  Future<void> _join() => _do(() => widget.sync.join(_code.text));

  @override
  Widget build(BuildContext context) => Scaffold(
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
              child: ListenableBuilder(
                listenable: widget.sync,
                builder: (context, _) => _body(context),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _body(BuildContext context) {
    final theme = Theme.of(context);
    final code = widget.sync.code;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Row(
          children: [
            const ScreenBack(),
            Expanded(
              child: Text(
                'Mes appareils',
                style: theme.textTheme.headlineMedium,
              ),
            ),
          ],
        ),
        ...code == null ? _off() : _on(theme, code),
        if (_error ?? widget.sync.error case final error?)
          Text(
            error,
            style: theme.textTheme.bodyLarge?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
      ],
    );
  }

  List<Widget> _off() => [
    const Text(
      'Ma liste et tes reprises de films et de séries peuvent suivre d’un '
      'appareil à l’autre. Ton abonnement reste sur chaque appareil.',
    ),
    const Text('Premier appareil ?'),
    FilledButton(
      key: const ValueKey('créer'),
      autofocus: !touchOnly,
      onPressed: _busy ? null : () => _do(widget.sync.create),
      child: Text(_busy ? 'Un instant…' : 'Créer un code'),
    ),
    const Text('Un autre appareil montre déjà un code ?'),
    TextField(
      controller: _code,
      enabled: !_busy,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.characters,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => unawaited(_join()),
      decoration: const InputDecoration(
        labelText: 'Code de l’autre appareil',
        hintText: 'XXXX-XXXX-XXXX-XXXX-XXXX',
        border: OutlineInputBorder(),
      ),
    ),
    FilledButton.tonal(
      onPressed: _busy ? null : _join,
      child: const Text('Relier cet appareil'),
    ),
  ];

  List<Widget> _on(ThemeData theme, String code) => [
    Text(
      'Sur l’autre appareil, ouvre cet écran et entre ce code. '
      'Garde-le pour toi : il donne accès à Ma liste.',
    ),
    FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(
        code,
        style: theme.textTheme.headlineMedium?.copyWith(
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    ),
    Text(
      switch (widget.sync.syncedAt) {
        final at? when DateTime.now().difference(at).inMinutes < 1 =>
          'Synchronisé à l’instant.',
        final at? => 'Synchronisé ${ageOf(at)}.',
        null => 'Pas encore synchronisé.',
      },
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall,
    ),
    FilledButton(
      autofocus: !touchOnly,
      onPressed: _busy ? null : () => Navigator.of(context).pop(),
      child: const Text('Terminé'),
    ),
    TextButton(
      onPressed: _busy ? null : () => _do(widget.sync.leave),
      child: const Text('Délier cet appareil'),
    ),
    TextButton(
      onPressed: _busy
          ? null
          : () => _do(() => widget.sync.leave(everywhere: true)),
      child: const Text('Arrêter partout et effacer la copie en ligne'),
    ),
  ];
}
