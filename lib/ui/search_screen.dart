import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../catalog/catalog.dart';
import '../favorites/favorites.dart';
import '../xtream/client.dart';
import 'channel_tile.dart';

/// Recherche de chaînes dans la copie locale, au fil de la frappe.
class SearchScreen extends StatefulWidget {
  const SearchScreen({
    super.key,
    required this.catalog,
    required this.client,
    required this.favorites,
    this.replacing,
  });

  final Catalog catalog;
  final XtreamClient client;
  final Favorites favorites;

  /// Nom du favori à remplacer. L'écran rend alors la chaîne choisie au lieu de
  /// la jouer.
  final String? replacing;

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final _text = TextEditingController(text: widget.replacing);
  final _field = FocusNode();
  List<FoundChannel> _found = const [];

  /// Texte des résultats affichés.
  String _searched = '';

  @override
  void initState() {
    super.initState();
    if (widget.replacing case final name?) unawaited(_search(name));
  }

  @override
  void dispose() {
    _text.dispose();
    _field.dispose();
    super.dispose();
  }

  Future<void> _search(String text) async {
    final found = await widget.catalog.search(text);
    // Une recherche plus récente est partie entre-temps.
    if (!mounted || text != _text.text) return;
    setState(() {
      _found = found;
      _searched = text.trim();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 16, 12),
              child: Row(
                spacing: 8,
                children: [
                  const BackButton(),
                  Expanded(
                    // Le champ garde les flèches pour lui; à la manette, bas
                    // doit mener aux résultats.
                    child: CallbackShortcuts(
                      bindings: {
                        const SingleActivator(LogicalKeyboardKey.arrowDown):
                            _field.nextFocus,
                      },
                      child: TextField(
                        controller: _text,
                        focusNode: _field,
                        autofocus: true,
                        autocorrect: false,
                        enableSuggestions: false,
                        textInputAction: TextInputAction.search,
                        onChanged: (text) => unawaited(_search(text)),
                        onEditingComplete: () => _found.isEmpty
                            ? _field.unfocus()
                            : _field.nextFocus(),
                        decoration: const InputDecoration(
                          hintText: 'Chercher une chaîne',
                          prefixIcon: Icon(Icons.search),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _found.isEmpty
                  ? Center(
                      child: Text(
                        _searched.isEmpty
                            ? 'Écris le début d’un nom : « rds », « tf1 »…'
                            : 'Aucune chaîne pour « $_searched ».',
                      ),
                    )
                  : ListView.builder(
                      key: ValueKey(_searched),
                      itemCount: _found.length,
                      itemBuilder: (_, i) => ChannelTile(
                        channel: _found[i].channel,
                        category: _found[i].category,
                        client: widget.client,
                        catalog: widget.catalog,
                        favorites: widget.favorites,
                        onPicked: widget.replacing == null
                            ? null
                            : () =>
                                  Navigator.of(context).pop(_found[i].channel),
                      ),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}
