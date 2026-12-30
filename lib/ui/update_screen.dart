import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../update/updates.dart';
import '../version.dart';

/// Télécharge la nouvelle version, puis ouvre l'installateur. Quitter l'écran
/// arrête le téléchargement : la lecture garde toute la connexion.
class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key, required this.updates, required this.release});

  final Updates updates;
  final Release release;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  StreamSubscription<double>? _download;
  double _part = 0;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    unawaited(_download?.cancel());
    super.dispose();
  }

  void _start() {
    _error = null;
    _part = 0;
    _download = widget.updates
        .download(widget.release)
        .listen(
          (part) => setState(() => _part = part),
          onError: (Object e) => _fail(e),
          onDone: () {
            if (_error != null) return;
            setState(() => _done = true);
            unawaited(_install());
          },
          cancelOnError: true,
        );
  }

  void _fail(Object error) => setState(
    () => _error = error is UpdateException
        ? error.message
        : 'La mise à jour a échoué.',
  );

  Future<void> _install() async {
    try {
      await widget.updates.install(widget.release);
    } on Exception catch (e) {
      if (mounted) _fail(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = _error;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 16,
              children: [
                Text(
                  'Version ${widget.release.version}',
                  style: theme.textTheme.headlineMedium,
                ),
                Text(
                  [
                    if (widget.release.notes.isNotEmpty) widget.release.notes,
                    'Tu as la $appVersion. Ta liste et tes reprises restent.',
                  ].join('\n'),
                ),
                if (error != null)
                  Text(
                    error,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  )
                else if (_done)
                  const Text(
                    'Prête. La première fois, Android demande d’autoriser '
                    '« Trivue » à installer des applis : active-le, puis '
                    'reviens ici.',
                  )
                else ...[
                  LinearProgressIndicator(value: _part == 0 ? null : _part),
                  Text('Téléchargement… ${(_part * 100).round()} %'),
                ],
                if (error != null || _done)
                  FilledButton(
                    key: ValueKey(_done),
                    autofocus: true,
                    onPressed: _done ? _install : () => setState(_start),
                    child: Text(_done ? 'Installer' : 'Réessayer'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Plus tard'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
