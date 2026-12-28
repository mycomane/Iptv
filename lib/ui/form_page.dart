import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'touch.dart';

/// Une colonne de texte, de champs et de boutons. Un champ de texte garde les
/// flèches pour lui; à la manette, haut et bas doivent changer de ligne.
class FormPage extends StatelessWidget {
  const FormPage({
    super.key,
    required this.title,
    required this.children,
    this.error,
  });

  final String title;
  final List<Widget> children;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
                            title,
                            style: theme.textTheme.headlineMedium,
                          ),
                        ),
                      ],
                    ),
                    ...children,
                    if (error case final error?)
                      Text(
                        error,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          color: theme.colorScheme.error,
                        ),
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
